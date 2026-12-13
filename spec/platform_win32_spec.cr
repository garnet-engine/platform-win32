require "spec"
require "../src/garnet-platform-win32"

describe Garnet::Platform::Win32KeyMap do
  it "maps Win32 VK codes and extended/scancode bits to neutral keys" do
    Garnet::Platform::Win32KeyMap.key(0x41).should eq Garnet::Input::Key::A
    Garnet::Platform::Win32KeyMap.key(0x0D, 0_i64).should eq Garnet::Input::Key::Enter
    Garnet::Platform::Win32KeyMap.key(0x0D, 1_i64 << 24).should eq Garnet::Input::Key::KpEnter
    Garnet::Platform::Win32KeyMap.key(0x10, 0x2A_i64 << 16).should eq Garnet::Input::Key::LeftShift
    Garnet::Platform::Win32KeyMap.key(0x10, 0x36_i64 << 16).should eq Garnet::Input::Key::RightShift
    Garnet::Platform::Win32KeyMap.key(0x11, 0_i64).should eq Garnet::Input::Key::LeftControl
    Garnet::Platform::Win32KeyMap.key(0x11, 1_i64 << 24).should eq Garnet::Input::Key::RightControl
    Garnet::Platform::Win32KeyMap.key(0x5B).should eq Garnet::Input::Key::LeftSuper
    Garnet::Platform::Win32KeyMap.key(0xFF).should eq Garnet::Input::Key::Unknown
  end

  it "round-trips UTF-16LE strings and surrogate pairs" do
    encoded = Garnet::Platform::Win32KeyMap.to_utf16z("Garnet 💎")
    encoded.last.should eq 0_u16
    Garnet::Platform::Win32KeyMap.from_utf16(encoded).should eq "Garnet 💎"
    Garnet::Platform::Win32KeyMap.combine_surrogates(0xD83D_u16, 0xDC8E_u16).should eq '💎'
  end
end

{% if flag?(:win32) %}
  describe Garnet::Platform::Win32Host do
    it "opens a hidden Win32Window, exposes HWND/HINSTANCE, wakes events, and creates a WGL context" do
      options = Garnet::Platform::WindowOptions.new(
        width: 240, height: 160, title: "Win32 Host Spec", visible: false,
        graphics_api: Garnet::Platform::GraphicsAPI::OpenGL,
      )
      Garnet::Platform::Win32Host.open(options) do |window|
        window.host_kind.should eq Garnet::Platform::HostKind::Win32
        handles = window.native_handles
        handles.hwnd.null?.should be_false
        handles.hinstance.null?.should be_false
        handles.vulkan_extensions.should contain "VK_KHR_win32_surface"

        window.dark_appearance = true
        window.dark_appearance = false
        window.closed?.should be_false
        window.title = "Renamed Win32"
        window.cursor = Garnet::Input::Cursor::Hand
        window.cursor = Garnet::Input::Cursor::Arrow
        window.wake_events
        window.poll_events.should be_true
        window.make_gl_context_current
        window.swap_gl_buffers
        window.detach_gl_context
      end
    end
  end
{% end %}
