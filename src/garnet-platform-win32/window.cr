{% skip_file unless flag?(:win32) %}

module Garnet::Platform
  # First-party native Windows desktop `Window` backed directly by Win32
  # (`user32`, `gdi32`, `shell32`, `opengl32`) with zero external C libraries.
  class Win32Window < Window
    private alias W = LibGarnetWin32

    CS_OWNDC                      =      0x0020_u32
    WS_OVERLAPPED                 = 0x0000_0000_u32
    WS_CAPTION                    = 0x00C0_0000_u32
    WS_SYSMENU                    = 0x0008_0000_u32
    WS_THICKFRAME                 = 0x0004_0000_u32
    WS_MINIMIZEBOX                = 0x0002_0000_u32
    WS_MAXIMIZEBOX                = 0x0001_0000_u32
    SW_HIDE                       =               0
    SW_MAXIMIZE                   =               3
    SW_SHOW                       =               5
    SW_MINIMIZE                   =               6
    SW_RESTORE                    =               9
    SWP_NOSIZE                    =      0x0001_u32
    SWP_NOMOVE                    =      0x0002_u32
    SWP_NOZORDER                  =      0x0004_u32
    SWP_FRAMECHANGED              =      0x0020_u32
    DWMWA_USE_IMMERSIVE_DARK_MODE =          20_u32
    HTCAPTION                     =           2_u64
    WM_NCCALCSIZE                 =      0x0083_u32
    WM_NCLBUTTONDOWN              =      0x00A1_u32
    PM_REMOVE                     =      0x0001_u32
    QS_ALLINPUT                   =      0x04FF_u32
    TME_LEAVE                     = 0x0000_0002_u32
    CF_UNICODETEXT                =          13_u32
    GMEM_MOVEABLE                 =      0x0002_u32
    CW_USEDEFAULT                 = -0x80000000_i32
    WHEEL_DELTA                   =       120.0_f32
    DPI_AWARENESS_V2              =          -4_i64

    WM_SIZE        = 0x0005_u32
    WM_SETFOCUS    = 0x0007_u32
    WM_KILLFOCUS   = 0x0008_u32
    WM_CLOSE       = 0x0010_u32
    WM_SETCURSOR   = 0x0020_u32
    WM_KEYDOWN     = 0x0100_u32
    WM_KEYUP       = 0x0101_u32
    WM_CHAR        = 0x0102_u32
    WM_SYSKEYDOWN  = 0x0104_u32
    WM_SYSKEYUP    = 0x0105_u32
    WM_MOUSEMOVE   = 0x0200_u32
    WM_LBUTTONDOWN = 0x0201_u32
    WM_LBUTTONUP   = 0x0202_u32
    WM_RBUTTONDOWN = 0x0204_u32
    WM_RBUTTONUP   = 0x0205_u32
    WM_MBUTTONDOWN = 0x0207_u32
    WM_MBUTTONUP   = 0x0208_u32
    WM_MOUSEWHEEL  = 0x020A_u32
    WM_XBUTTONDOWN = 0x020B_u32
    WM_XBUTTONUP   = 0x020C_u32
    WM_MOUSEHWHEEL = 0x020E_u32
    WM_DROPFILES   = 0x0233_u32
    WM_MOUSELEAVE  = 0x02A3_u32
    WM_APP_WAKE    = 0x8000_u32

    PFD_DRAW_TO_WINDOW = 0x0000_0004_u32
    PFD_SUPPORT_OPENGL = 0x0000_0020_u32
    PFD_DOUBLEBUFFER   = 0x0000_0001_u32
    PFD_TYPE_RGBA      =            0_u8
    PFD_MAIN_PLANE     =            0_u8

    WGL_CONTEXT_MAJOR_VERSION_ARB = 0x2091
    WGL_CONTEXT_MINOR_VERSION_ARB = 0x2092
    WGL_CONTEXT_PROFILE_MASK_ARB  = 0x9126
    WGL_CONTEXT_CORE_PROFILE_BIT  = 0x0001

    @@class_registered = false
    @@windows = {} of Void* => Win32Window

    @hwnd : W::HWND = Pointer(Void).null
    @hinstance : W::HINSTANCE = Pointer(Void).null
    @hdc : W::HDC = Pointer(Void).null
    @hglrc : W::HGLRC = Pointer(Void).null
    @cursor_handle : W::HCURSOR = Pointer(Void).null
    @cursor_hidden = false
    @tracking_mouse = false
    @last_mouse = {0_f32, 0_f32}
    @high_surrogate : UInt16 = 0_u16
    @close_requested = false
    @closed = false
    @unified_titlebar = false
    @events = Deque(WindowEvent).new

    def initialize(options : WindowOptions)
      @unified_titlebar = options.unified_titlebar
      @hinstance = W.get_module_handle_w(Pointer(UInt16).null)
      W.set_process_dpi_awareness_context(DPI_AWARENESS_V2)
      register_window_class(@hinstance)

      style = WS_OVERLAPPED | WS_CAPTION | WS_SYSMENU | WS_MINIMIZEBOX
      style |= WS_THICKFRAME | WS_MAXIMIZEBOX if options.resizable
      rect = W::RECT.new(left: 0, top: 0, right: options.width, bottom: options.height)
      W.adjust_window_rect_ex(pointerof(rect), style, 0, 0)

      class_name = Win32KeyMap.to_utf16z("GarnetWin32Window")
      title_w = Win32KeyMap.to_utf16z(options.title)
      @hwnd = W.create_window_ex_w(0_u32, class_name.to_unsafe, title_w.to_unsafe, style,
        CW_USEDEFAULT, CW_USEDEFAULT, rect.right - rect.left, rect.bottom - rect.top,
        Pointer(Void).null, Pointer(Void).null, @hinstance, Pointer(Void).null)
      raise Error.new("CreateWindowExW failed") if @hwnd.null?

      @@windows[@hwnd] = self
      @cursor_handle = W.load_cursor_w(Pointer(Void).null, Pointer(Void).new(32512_u64))
      W.drag_accept_files(@hwnd, 1)

      begin
        if @unified_titlebar
          margins = W::MARGINS.new(left_width: 0, right_width: 0, top_height: 1, bottom_height: 0)
          W.dwm_extend_frame_into_client_area(@hwnd, pointerof(margins))
          W.set_window_pos(@hwnd, Pointer(Void).null, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER | SWP_FRAMECHANGED)
        end
        if !(dark = options.dark_appearance).nil?
          self.dark_appearance = dark
        end
        setup_opengl(options.vsync) if options.graphics_api.open_gl?
        W.show_window(@hwnd, options.visible ? SW_SHOW : SW_HIDE)
      rescue ex
        close
        raise ex
      end
    end

    def host_kind : HostKind
      HostKind::Win32
    end

    def poll_events(& : WindowEvent ->) : Bool
      return false if @closed
      msg = uninitialized W::MSG
      while W.peek_message_w(pointerof(msg), @hwnd, 0_u32, 0_u32, PM_REMOVE) != 0
        W.translate_message(pointerof(msg))
        W.dispatch_message_w(pointerof(msg))
      end
      until @events.empty?
        yield @events.shift
      end
      !closed?
    end

    def wait_events(timeout : Time::Span) : Nil
      return if @closed || !@events.empty?
      ms = timeout.total_milliseconds.round.to_u32
      W.msg_wait_for_multiple_objects(0_u32, Pointer(Void*).null, 0, ms, QS_ALLINPUT)
    end

    def wake_events : Nil
      W.post_message_w(@hwnd, WM_APP_WAKE, 0_u64, 0_i64) unless @closed || @hwnd.null?
    end

    def framebuffer_size : Tuple(Int32, Int32)
      return {0, 0} if @closed || @hwnd.null?
      rect = uninitialized W::RECT
      W.get_client_rect(@hwnd, pointerof(rect))
      {rect.right - rect.left, rect.bottom - rect.top}
    end

    def logical_size : Tuple(Int32, Int32)
      fb_w, fb_h = framebuffer_size
      scale = dpi_scale
      return {fb_w, fb_h} if scale <= 0_f32
      {(fb_w / scale).round.to_i, (fb_h / scale).round.to_i}
    end

    def content_scale : Tuple(Float32, Float32)
      s = dpi_scale
      {s, s}
    end

    def focused? : Bool
      !@closed && W.get_focus == @hwnd
    end

    def iconified? : Bool
      !@closed && W.is_iconic(@hwnd) != 0
    end

    def close_requested? : Bool
      @close_requested
    end

    def close_requested=(close_requested : Bool)
      @close_requested = close_requested
    end

    def closed? : Bool
      @closed || @close_requested
    end

    def title=(title : String)
      return if @closed || @hwnd.null?
      W.set_window_text_w(@hwnd, Win32KeyMap.to_utf16z(title).to_unsafe)
    end

    def visible=(visible : Bool)
      return if @closed || @hwnd.null?
      W.show_window(@hwnd, visible ? SW_SHOW : SW_HIDE)
    end

    def cursor=(cursor : Garnet::Input::Cursor)
      if cursor.hidden?
        W.show_cursor(0) unless @cursor_hidden
        @cursor_hidden = true
        return
      end
      if @cursor_hidden
        W.show_cursor(1)
        @cursor_hidden = false
      end
      @cursor_handle = W.load_cursor_w(Pointer(Void).null, Pointer(Void).new(cursor_resource_id(cursor)))
      W.set_cursor(@cursor_handle)
    end

    def clipboard : String?
      return if W.open_clipboard(@hwnd) == 0
      begin
        handle = W.get_clipboard_data(CF_UNICODETEXT)
        return if handle.null?
        ptr = W.global_lock(handle).as(UInt16*)
        return if ptr.null?
        begin
          len = 0
          while ptr[len] != 0_u16
            len += 1
          end
          String.from_utf16(Slice.new(ptr, len))
        ensure
          W.global_unlock(handle)
        end
      ensure
        W.close_clipboard
      end
    end

    def clipboard=(clipboard : String)
      utf16 = Win32KeyMap.to_utf16z(clipboard)
      return if W.open_clipboard(@hwnd) == 0
      begin
        W.empty_clipboard
        bytes = (utf16.size * 2).to_u64
        handle = W.global_alloc(GMEM_MOVEABLE, bytes)
        return if handle.null?
        dest = W.global_lock(handle).as(UInt16*)
        unless dest.null?
          dest.copy_from(utf16.to_unsafe, utf16.size)
          W.global_unlock(handle)
          W.set_clipboard_data(CF_UNICODETEXT, handle)
        end
      ensure
        W.close_clipboard
      end
    end

    def query_modifiers : Garnet::Input::Modifiers
      mods = Garnet::Input::Modifiers::None
      mods |= Garnet::Input::Modifiers::Shift if W.get_key_state(0x10) < 0
      mods |= Garnet::Input::Modifiers::Control if W.get_key_state(0x11) < 0
      mods |= Garnet::Input::Modifiers::Alt if W.get_key_state(0x12) < 0
      mods |= Garnet::Input::Modifiers::Super if W.get_key_state(0x5B) < 0 || W.get_key_state(0x5C) < 0
      mods |= Garnet::Input::Modifiers::CapsLock if (W.get_key_state(0x14) & 1_i16) != 0
      mods |= Garnet::Input::Modifiers::NumLock if (W.get_key_state(0x90) & 1_i16) != 0
      mods
    end

    def native_handles : NativeHandles
      NativeHandles.new(
        hwnd: @hwnd,
        hinstance: @hinstance,
        vulkan_extensions: ["VK_KHR_surface", "VK_KHR_win32_surface"],
      )
    end

    def dark_appearance=(dark : Bool) : Bool
      unless @closed || @hwnd.null?
        val = dark ? 1_i32 : 0_i32
        W.dwm_set_window_attribute(@hwnd, DWMWA_USE_IMMERSIVE_DARK_MODE, pointerof(val).as(Void*), 4_u32)
      end
      dark
    end

    def toggle_maximize : Nil
      return if @closed || @hwnd.null?
      W.show_window(@hwnd, W.is_zoomed(@hwnd) != 0 ? SW_RESTORE : SW_MAXIMIZE)
    end

    def minimize : Nil
      return if @closed || @hwnd.null?
      W.show_window(@hwnd, SW_MINIMIZE)
    end

    def begin_drag : Nil
      return if @closed || @hwnd.null?
      W.release_capture
      W.send_message_w(@hwnd, WM_NCLBUTTONDOWN, HTCAPTION, 0_i64)
    end

    def make_gl_context_current : Nil
      raise UnsupportedError.new("Win32 window has no OpenGL context") if @hglrc.null? || @hdc.null?
      raise Error.new("wglMakeCurrent failed") if W.wgl_make_current(@hdc, @hglrc) == 0
    end

    def detach_gl_context : Nil
      W.wgl_make_current(Pointer(Void).null, Pointer(Void).null) unless @hglrc.null?
    end

    def swap_gl_buffers : Nil
      raise UnsupportedError.new("Win32 window has no OpenGL context") if @hdc.null?
      W.swap_buffers(@hdc)
    end

    def gl_swap_interval=(interval : Int32) : Int32
      addr = W.wgl_get_proc_address("wglSwapIntervalEXT")
      unless addr.null?
        Proc(Int32, Int32).new(addr, Pointer(Void).null).call(interval)
      end
      interval
    end

    def close : Nil
      return if @closed
      @closed = true
      if @cursor_hidden
        W.show_cursor(1)
        @cursor_hidden = false
      end
      unless @hglrc.null?
        W.wgl_make_current(Pointer(Void).null, Pointer(Void).null)
        W.wgl_delete_context(@hglrc)
        @hglrc = Pointer(Void).null
      end
      unless @hdc.null? || @hwnd.null?
        W.release_dc(@hwnd, @hdc)
        @hdc = Pointer(Void).null
      end
      unless @hwnd.null?
        @@windows.delete(@hwnd)
        W.destroy_window(@hwnd)
        @hwnd = Pointer(Void).null
      end
    end

    protected def handle_message(msg : UInt32, w_param : UInt64, l_param : Int64) : Int64?
      case msg
      when WM_NCCALCSIZE
        return 0_i64 if @unified_titlebar && w_param != 0_u64
        nil
      when WM_CLOSE
        @close_requested = true
        @events << WindowEvent.close_requested
        0_i64
      when WM_SETFOCUS  then @events << WindowEvent.focus(true); 0_i64
      when WM_KILLFOCUS then @events << WindowEvent.focus(false); 0_i64
      when WM_SIZE
        lw, lh = logical_size
        fb_w, fb_h = framebuffer_size
        @events << WindowEvent.resize(lw, lh, fb_w, fb_h)
        0_i64
      when WM_SETCURSOR
        if (l_param & 0xFFFF_i64) == 1_i64 && !@cursor_handle.null?
          W.set_cursor(@cursor_handle)
          return 1_i64
        end
        nil
      when WM_APP_WAKE then 0_i64
      else                  handle_input_message(msg, w_param, l_param)
      end
    end

    private def handle_input_message(msg : UInt32, w_param : UInt64, l_param : Int64) : Int64?
      case msg
      when WM_KEYDOWN, WM_SYSKEYDOWN, WM_KEYUP, WM_SYSKEYUP
        handle_key_msg(msg, w_param, l_param)
        0_i64
      when WM_CHAR
        handle_char_msg(w_param.to_u16)
        0_i64
      when WM_MOUSEMOVE, WM_MOUSELEAVE
        handle_mouse_move_msg(msg, l_param)
        0_i64
      when WM_LBUTTONDOWN, WM_LBUTTONUP, WM_RBUTTONDOWN, WM_RBUTTONUP, WM_MBUTTONDOWN, WM_MBUTTONUP,
           WM_XBUTTONDOWN, WM_XBUTTONUP
        handle_mouse_button_msg(msg, w_param, l_param)
        0_i64
      when WM_MOUSEWHEEL, WM_MOUSEHWHEEL
        handle_wheel_msg(msg, w_param)
        0_i64
      when WM_DROPFILES
        handle_drop_msg(Pointer(Void).new(w_param))
        0_i64
      end
    end

    private def handle_key_msg(msg : UInt32, w_param : UInt64, l_param : Int64) : Nil
      key = Win32KeyMap.key(w_param.to_i32, l_param)
      transition = if msg == WM_KEYUP || msg == WM_SYSKEYUP
                     Garnet::Input::Transition::Release
                   elsif (l_param & (1_i64 << 30)) != 0
                     Garnet::Input::Transition::Repeat
                   else
                     Garnet::Input::Transition::Press
                   end
      @events << WindowEvent.key(key, transition, query_modifiers)
    end

    private def handle_char_msg(unit : UInt16) : Nil
      if unit >= 0xD800_u16 && unit <= 0xDBFF_u16
        @high_surrogate = unit
        return
      end
      ch = if unit >= 0xDC00_u16 && unit <= 0xDFFF_u16 && @high_surrogate != 0_u16
             high = @high_surrogate
             @high_surrogate = 0_u16
             Win32KeyMap.combine_surrogates(high, unit)
           else
             @high_surrogate = 0_u16
             unit.to_u32.chr
           end
      return if ch.ord < 32 || ch.ord == 127
      @events << WindowEvent.text(ch.to_s)
    end

    private def handle_mouse_move_msg(msg : UInt32, l_param : Int64) : Nil
      if msg == WM_MOUSELEAVE
        @tracking_mouse = false
        @events << WindowEvent.cursor_enter(false)
        return
      end
      unless @tracking_mouse
        @tracking_mouse = true
        tme = W::TRACKMOUSEEVENT.new(cb_size: sizeof(W::TRACKMOUSEEVENT).to_u32, dw_flags: TME_LEAVE,
          hwnd_track: @hwnd, dw_hover_time: 0_u32)
        W.track_mouse_event(pointerof(tme))
        @events << WindowEvent.cursor_enter(true)
      end
      x, y = logical_point(l_param)
      dx = x - @last_mouse[0]
      dy = y - @last_mouse[1]
      @last_mouse = {x, y}
      @events << WindowEvent.mouse_move(x, y, dx, dy)
    end

    private def handle_mouse_button_msg(msg : UInt32, w_param : UInt64, l_param : Int64) : Nil
      button, pressed = decode_mouse_button(msg, w_param)
      x, y = logical_point(l_param)
      @last_mouse = {x, y}
      @events << WindowEvent.mouse_button(button, pressed, x, y, query_modifiers)
    end

    private def decode_mouse_button(msg : UInt32, w_param : UInt64) : Tuple(Garnet::Input::MouseButton, Bool)
      case msg
      when WM_LBUTTONDOWN then {Garnet::Input::MouseButton::Left, true}
      when WM_LBUTTONUP   then {Garnet::Input::MouseButton::Left, false}
      when WM_RBUTTONDOWN then {Garnet::Input::MouseButton::Right, true}
      when WM_RBUTTONUP   then {Garnet::Input::MouseButton::Right, false}
      when WM_MBUTTONDOWN then {Garnet::Input::MouseButton::Middle, true}
      when WM_MBUTTONUP   then {Garnet::Input::MouseButton::Middle, false}
      when WM_XBUTTONDOWN
        btn = ((w_param >> 16) & 0xFFFF_u64) == 1_u64 ? Garnet::Input::MouseButton::Back : Garnet::Input::MouseButton::Forward
        {btn, true}
      else
        btn = ((w_param >> 16) & 0xFFFF_u64) == 1_u64 ? Garnet::Input::MouseButton::Back : Garnet::Input::MouseButton::Forward
        {btn, false}
      end
    end

    private def handle_wheel_msg(msg : UInt32, w_param : UInt64) : Nil
      raw = ((w_param >> 16) & 0xFFFF_u64).to_u16.unsafe_as(Int16).to_f32 / WHEEL_DELTA
      dx, dy = msg == WM_MOUSEHWHEEL ? {raw, 0_f32} : {0_f32, raw}
      @events << WindowEvent.mouse_scroll(@last_mouse[0], @last_mouse[1], dx, dy)
    end

    private def handle_drop_msg(drop : W::HDROP) : Nil
      count = W.drag_query_file_w(drop, 0xFFFF_FFFF_u32, Pointer(UInt16).null, 0_u32)
      pt = W::POINT.new(x: 0, y: 0)
      W.drag_query_point(drop, pointerof(pt))
      paths = [] of String
      count.times do |i|
        len = W.drag_query_file_w(drop, i, Pointer(UInt16).null, 0_u32)
        next if len == 0
        buf = Slice(UInt16).new(len.to_i + 1, 0_u16)
        W.drag_query_file_w(drop, i, buf.to_unsafe, buf.size.to_u32)
        paths << Win32KeyMap.from_utf16(buf)
      end
      W.drag_finish(drop)
      scale = dpi_scale
      @events << WindowEvent.drop_files(paths, pt.x / scale, pt.y / scale) unless paths.empty?
    end

    private def logical_point(l_param : Int64) : Tuple(Float32, Float32)
      px = (l_param & 0xFFFF_i64).to_u16.unsafe_as(Int16).to_f32
      py = ((l_param >> 16) & 0xFFFF_i64).to_u16.unsafe_as(Int16).to_f32
      scale = dpi_scale
      {px / scale, py / scale}
    end

    private def dpi_scale : Float32
      return 1_f32 if @closed || @hwnd.null?
      dpi = W.get_dpi_for_window(@hwnd)
      dpi > 0 ? dpi.to_f32 / 96_f32 : 1_f32
    end

    private def cursor_resource_id(cursor : Garnet::Input::Cursor) : UInt64
      case cursor
      in .arrow?, .hidden?   then 32512_u64 # IDC_ARROW
      in .hand?              then 32649_u64 # IDC_HAND
      in .text?              then 32513_u64 # IDC_IBEAM
      in .crosshair?         then 32515_u64 # IDC_CROSS
      in .resize_horizontal? then 32644_u64 # IDC_SIZEWE
      in .resize_vertical?   then 32645_u64 # IDC_SIZENS
      in .move?              then 32646_u64 # IDC_SIZEALL
      in .forbidden?         then 32648_u64 # IDC_NO
      end
    end

    private def setup_opengl(vsync : Bool) : Nil
      @hdc = W.get_dc(@hwnd)
      raise Error.new("GetDC failed") if @hdc.null?
      pfd = W::PIXELFORMATDESCRIPTOR.new(
        n_size: sizeof(W::PIXELFORMATDESCRIPTOR).to_u16,
        n_version: 1_u16,
        dw_flags: PFD_DRAW_TO_WINDOW | PFD_SUPPORT_OPENGL | PFD_DOUBLEBUFFER,
        i_pixel_type: PFD_TYPE_RGBA,
        c_color_bits: 32_u8,
        c_depth_bits: 24_u8,
        c_stencil_bits: 8_u8,
        i_layer_type: PFD_MAIN_PLANE,
      )
      fmt = W.choose_pixel_format(@hdc, pointerof(pfd))
      raise Error.new("ChoosePixelFormat failed") if fmt == 0
      raise Error.new("SetPixelFormat failed") if W.set_pixel_format(@hdc, fmt, pointerof(pfd)) == 0
      legacy = W.wgl_create_context(@hdc)
      raise Error.new("wglCreateContext failed") if legacy.null?
      W.wgl_make_current(@hdc, legacy)

      create_arb = W.wgl_get_proc_address("wglCreateContextAttribsARB")
      if !create_arb.null?
        attribs = StaticArray[
          WGL_CONTEXT_MAJOR_VERSION_ARB, 3,
          WGL_CONTEXT_MINOR_VERSION_ARB, 3,
          WGL_CONTEXT_PROFILE_MASK_ARB, WGL_CONTEXT_CORE_PROFILE_BIT,
          0,
        ]
        core = Proc(W::HDC, W::HGLRC, Int32*, W::HGLRC).new(create_arb, Pointer(Void).null).call(
          @hdc, Pointer(Void).null, attribs.to_unsafe
        )
        if !core.null?
          W.wgl_make_current(@hdc, core)
          W.wgl_delete_context(legacy)
          @hglrc = core
        else
          @hglrc = legacy
        end
      else
        @hglrc = legacy
      end
      self.gl_swap_interval = vsync ? 1 : 0
    end

    private def register_window_class(hinstance : W::HINSTANCE) : Nil
      return if @@class_registered
      class_name = Win32KeyMap.to_utf16z("GarnetWin32Window")
      wndproc = ->(hwnd : W::HWND, msg : UInt32, w_param : UInt64, l_param : Int64) : Int64 do
        if win = @@windows[hwnd]?
          if handled = win.handle_message(msg, w_param, l_param)
            return handled
          end
        end
        W.def_window_proc_w(hwnd, msg, w_param, l_param)
      end
      wc = W::WNDCLASSEXW.new(
        cb_size: sizeof(W::WNDCLASSEXW).to_u32,
        style: CS_OWNDC,
        lpfn_wnd_proc: wndproc,
        cb_cls_extra: 0,
        cb_wnd_extra: 0,
        h_instance: hinstance,
        h_icon: Pointer(Void).null,
        h_cursor: W.load_cursor_w(Pointer(Void).null, Pointer(Void).new(32512_u64)),
        hbr_background: Pointer(Void).null,
        lpsz_menu_name: Pointer(UInt16).null,
        lpsz_class_name: class_name.to_unsafe,
        h_icon_sm: Pointer(Void).null,
      )
      raise Error.new("RegisterClassExW failed") if W.register_class_ex_w(pointerof(wc)) == 0
      @@class_registered = true
    end
  end

  # Scoped `WindowHost` opening a first-party Win32 window on Windows.
  class Win32Host
    include WindowHost

    def self.open(options : WindowOptions, & : Win32Window ->)
      window = Win32Window.new(options)
      begin
        yield window
      ensure
        window.close
      end
    end

    def open(options : WindowOptions, & : Window ->)
      Win32Host.open(options) { |window| yield window }
    end
  end
end
