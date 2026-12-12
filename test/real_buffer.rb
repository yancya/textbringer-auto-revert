# frozen_string_literal: true

require "textbringer"
require "tmpdir"
require "fileutils"
require "test/unit"

# Keep real Buffer and save_buffer behavior, without starting curses.
class Textbringer::GlobalMinorMode
  def self.message(*) = nil
end

require "textbringer/auto-revert"

class RealBufferTest < Test::Unit::TestCase
  include Textbringer
  include Textbringer::Commands

  def setup
    GlobalAutoRevertMode.stop_timer
    @dir = Dir.mktmpdir
    @path = File.join(@dir, "sample")
    @buffer = Buffer.find_file(@path)
    Buffer.current = @buffer
  end

  def teardown
    @buffer.kill
    FileUtils.remove_entry(@dir)
  end

  test "failed reload preserves text, point, marks and undo, and can retry" do
    @buffer.insert("original")
    @buffer.save
    @buffer.goto_char(3)
    mark = @buffer.new_mark
    # Remove the file between the mtime check and the actual read.
    @buffer.define_singleton_method(:file_modified?) do
      changed = super()
      File.unlink(file_name)
      singleton_class.remove_method(:file_modified?)
      changed
    end
    File.utime(Time.at(1), Time.at(1), @path)
    GlobalAutoRevertMode.check_buffer(@buffer)
    assert_true @buffer[:auto_revert_error_warned]
    assert_equal "original", @buffer.to_s
    assert_equal 3, @buffer.point
    assert_equal 3, mark.location
    assert_false @buffer.modified?
    @buffer.undo
    assert_equal "", @buffer.to_s
    @buffer.redo
    @buffer.modified = false
    File.binwrite(@path, "updated\r\n")
    File.utime(Time.at(2), Time.at(2), @path)
    GlobalAutoRevertMode.check_buffer(@buffer)
    assert_equal "updated\n", @buffer.to_s
    assert_equal :dos, @buffer.file_format
    assert_false @buffer.file_modified?
  end

  test "a new unedited buffer adopts the externally created file once" do
    File.write(@path, "external")
    GlobalAutoRevertMode.check_buffer(@buffer)
    assert_equal "external", @buffer.to_s
    assert_false @buffer.new_file?
    assert_false @buffer.modified?
    assert_false @buffer.file_modified?
  end

  test "saving before the first scan asks before overwriting an external creation" do
    @buffer.insert("local")
    File.write(@path, "external")
    save_buffer
    assert_equal "external", File.read(@path)
    assert_equal "local", @buffer.to_s
    assert_true @asked
    GlobalAutoRevertMode.check_buffer(@buffer)
    assert_true @buffer[:auto_revert_warned]
    assert_true @buffer.modified?
  end

  test "only an enabled mode treats an external creation as a conflict" do
    assert_false @buffer.file_modified?
    File.write(@path, "external")
    GlobalAutoRevertMode.enabled = false
    assert_false @buffer.file_modified?
  ensure
    GlobalAutoRevertMode.enabled = true
  end

  def yes_or_no?(*)
    @asked = true
    false
  end

  def message(*) = nil
end
