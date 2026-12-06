module Garnet::Platform
  # Maps Windows virtual key codes (`VK_*`) and `lParam` scancode/extended bits
  # to backend-neutral `Garnet::Input::Key` values, plus UTF-16 helpers.
  module Win32KeyMap
    alias K = Garnet::Input::Key

    VK_MAP = {
      0x08 => K::Backspace,
      0x09 => K::Tab,
      0x0D => K::Enter,
      0x13 => K::Pause,
      0x14 => K::CapsLock,
      0x1B => K::Escape,
      0x20 => K::Space,
      0x21 => K::PageUp,
      0x22 => K::PageDown,
      0x23 => K::End,
      0x24 => K::Home,
      0x25 => K::Left,
      0x26 => K::Up,
      0x27 => K::Right,
      0x28 => K::Down,
      0x2C => K::PrintScreen,
      0x2D => K::Insert,
      0x2E => K::Delete,
      0x30 => K::Num0, 0x31 => K::Num1, 0x32 => K::Num2, 0x33 => K::Num3, 0x34 => K::Num4,
      0x35 => K::Num5, 0x36 => K::Num6, 0x37 => K::Num7, 0x38 => K::Num8, 0x39 => K::Num9,
      0x41 => K::A, 0x42 => K::B, 0x43 => K::C, 0x44 => K::D, 0x45 => K::E, 0x46 => K::F,
      0x47 => K::G, 0x48 => K::H, 0x49 => K::I, 0x4A => K::J, 0x4B => K::K, 0x4C => K::L,
      0x4D => K::M, 0x4E => K::N, 0x4F => K::O, 0x50 => K::P, 0x51 => K::Q, 0x52 => K::R,
      0x53 => K::S, 0x54 => K::T, 0x55 => K::U, 0x56 => K::V, 0x57 => K::W, 0x58 => K::X,
      0x59 => K::Y, 0x5A => K::Z,
      0x5B => K::LeftSuper,
      0x5C => K::RightSuper,
      0x5D => K::Menu,
      0x60 => K::Kp0, 0x61 => K::Kp1, 0x62 => K::Kp2, 0x63 => K::Kp3, 0x64 => K::Kp4,
      0x65 => K::Kp5, 0x66 => K::Kp6, 0x67 => K::Kp7, 0x68 => K::Kp8, 0x69 => K::Kp9,
      0x6A => K::KpMultiply,
      0x6B => K::KpAdd,
      0x6D => K::KpSubtract,
      0x6E => K::KpDecimal,
      0x6F => K::KpDivide,
      0x70 => K::F1, 0x71 => K::F2, 0x72 => K::F3, 0x73 => K::F4, 0x74 => K::F5, 0x75 => K::F6,
      0x76 => K::F7, 0x77 => K::F8, 0x78 => K::F9, 0x79 => K::F10, 0x7A => K::F11, 0x7B => K::F12,
      0x90 => K::NumLock,
      0x91 => K::ScrollLock,
      0xA0 => K::LeftShift,
      0xA1 => K::RightShift,
      0xA2 => K::LeftControl,
      0xA3 => K::RightControl,
      0xA4 => K::LeftAlt,
      0xA5 => K::RightAlt,
      0xBA => K::Semicolon,
      0xBB => K::Equal,
      0xBC => K::Comma,
      0xBD => K::Minus,
      0xBE => K::Period,
      0xBF => K::Slash,
      0xC0 => K::GraveAccent,
      0xDB => K::LeftBracket,
      0xDC => K::Backslash,
      0xDD => K::RightBracket,
      0xDE => K::Apostrophe,
    }

    # Translates a `WM_KEYDOWN`/`WM_KEYUP` virtual-key *vk* and *lparam* into a
    # neutral key, resolving left/right Shift, Ctrl, Alt, and keypad Enter.
    def self.key(vk : Int32, lparam : Int64 = 0_i64) : Garnet::Input::Key
      extended = ((lparam >> 24) & 1_i64) != 0
      scancode = ((lparam >> 16) & 0xFF_i64).to_i32
      case vk
      when 0x0D then extended ? K::KpEnter : K::Enter
      when 0x10 then scancode == 0x36 ? K::RightShift : K::LeftShift
      when 0x11 then extended ? K::RightControl : K::LeftControl
      when 0x12 then extended ? K::RightAlt : K::LeftAlt
      else           VK_MAP[vk]? || K::Unknown
      end
    end

    # Encodes a UTF-8 Crystal `String` into a NUL-terminated UTF-16LE buffer.
    def self.to_utf16z(text : String) : Slice(UInt16)
      utf16 = text.to_utf16
      out_buf = Slice(UInt16).new(utf16.size + 1, 0_u16)
      out_buf.copy_from(utf16.to_unsafe, utf16.size) unless utf16.empty?
      out_buf
    end

    # Decodes a UTF-16LE slice (stopping at the first NUL if present) to UTF-8.
    def self.from_utf16(slice : Slice(UInt16)) : String
      length = slice.index(0_u16) || slice.size
      String.from_utf16(slice[0, length])
    end

    # Combines a high/low UTF-16 surrogate pair into a Unicode scalar `Char`.
    def self.combine_surrogates(high : UInt16, low : UInt16) : Char
      codepoint = 0x10000_u32 + ((high.to_u32 - 0xD800_u32) << 10) + (low.to_u32 - 0xDC00_u32)
      codepoint.chr
    end
  end
end
