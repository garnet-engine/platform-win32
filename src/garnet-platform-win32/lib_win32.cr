{% skip_file unless flag?(:win32) %}

@[Link("user32")]
@[Link("gdi32")]
@[Link("shell32")]
@[Link("kernel32")]
@[Link("opengl32")]
@[Link("dwmapi")]
lib LibGarnetWin32
  alias HWND = Void*
  alias HINSTANCE = Void*
  alias HDC = Void*
  alias HGLRC = Void*
  alias HCURSOR = Void*
  alias HICON = Void*
  alias HBRUSH = Void*
  alias HMENU = Void*
  alias HDROP = Void*
  alias HGLOBAL = Void*
  alias WPARAM = UInt64
  alias LPARAM = Int64
  alias LRESULT = Int64
  alias ATOM = UInt16
  alias BOOL = Int32
  alias UINT = UInt32
  alias DWORD = UInt32
  alias WORD = UInt16
  alias WNDPROC = (HWND, UINT, WPARAM, LPARAM) -> LRESULT

  struct POINT
    x : Int32
    y : Int32
  end

  struct RECT
    left : Int32
    top : Int32
    right : Int32
    bottom : Int32
  end

  struct MARGINS
    left_width : Int32
    right_width : Int32
    top_height : Int32
    bottom_height : Int32
  end

  struct MSG
    hwnd : HWND
    message : UINT
    w_param : WPARAM
    l_param : LPARAM
    time : DWORD
    pt : POINT
  end

  struct WNDCLASSEXW
    cb_size : UINT
    style : UINT
    lpfn_wnd_proc : WNDPROC
    cb_cls_extra : Int32
    cb_wnd_extra : Int32
    h_instance : HINSTANCE
    h_icon : HICON
    h_cursor : HCURSOR
    hbr_background : HBRUSH
    lpsz_menu_name : UInt16*
    lpsz_class_name : UInt16*
    h_icon_sm : HICON
  end

  struct TRACKMOUSEEVENT
    cb_size : DWORD
    dw_flags : DWORD
    hwnd_track : HWND
    dw_hover_time : DWORD
  end

  struct PIXELFORMATDESCRIPTOR
    n_size : WORD
    n_version : WORD
    dw_flags : DWORD
    i_pixel_type : UInt8
    c_color_bits : UInt8
    c_red_bits : UInt8
    c_red_shift : UInt8
    c_green_bits : UInt8
    c_green_shift : UInt8
    c_blue_bits : UInt8
    c_blue_shift : UInt8
    c_alpha_bits : UInt8
    c_alpha_shift : UInt8
    c_accum_bits : UInt8
    c_accum_red_bits : UInt8
    c_accum_green_bits : UInt8
    c_accum_blue_bits : UInt8
    c_accum_alpha_bits : UInt8
    c_depth_bits : UInt8
    c_stencil_bits : UInt8
    c_aux_buffers : UInt8
    i_layer_type : UInt8
    b_reserved : UInt8
    dw_layer_mask : DWORD
    dw_visible_mask : DWORD
    dw_damage_mask : DWORD
  end

  fun get_module_handle_w = GetModuleHandleW(name : UInt16*) : HINSTANCE
  fun register_class_ex_w = RegisterClassExW(cls : WNDCLASSEXW*) : ATOM
  fun create_window_ex_w = CreateWindowExW(ex_style : DWORD, class_name : UInt16*, window_name : UInt16*,
                                           style : DWORD, x : Int32, y : Int32, width : Int32, height : Int32,
                                           parent : HWND, menu : HMENU, instance : HINSTANCE, param : Void*) : HWND
  fun destroy_window = DestroyWindow(hwnd : HWND) : BOOL
  fun def_window_proc_w = DefWindowProcW(hwnd : HWND, msg : UINT, w_param : WPARAM, l_param : LPARAM) : LRESULT
  fun show_window = ShowWindow(hwnd : HWND, cmd : Int32) : BOOL
  fun is_zoomed = IsZoomed(hwnd : HWND) : BOOL
  fun set_window_pos = SetWindowPos(hwnd : HWND, insert_after : HWND, x : Int32, y : Int32, cx : Int32, cy : Int32, flags : UINT) : BOOL
  fun send_message_w = SendMessageW(hwnd : HWND, msg : UINT, w_param : WPARAM, l_param : LPARAM) : LRESULT
  fun release_capture = ReleaseCapture : BOOL
  fun dwm_set_window_attribute = DwmSetWindowAttribute(hwnd : HWND, attr : DWORD, val : Void*, size : DWORD) : Int32
  fun dwm_extend_frame_into_client_area = DwmExtendFrameIntoClientArea(hwnd : HWND, margins : MARGINS*) : Int32
  fun set_window_text_w = SetWindowTextW(hwnd : HWND, text : UInt16*) : BOOL
  fun get_client_rect = GetClientRect(hwnd : HWND, rect : RECT*) : BOOL
  fun adjust_window_rect_ex = AdjustWindowRectEx(rect : RECT*, style : DWORD, menu : BOOL, ex_style : DWORD) : BOOL
  fun get_focus = GetFocus : HWND
  fun is_iconic = IsIconic(hwnd : HWND) : BOOL
  fun get_dpi_for_window = GetDpiForWindow(hwnd : HWND) : UINT
  fun set_process_dpi_awareness_context = SetProcessDpiAwarenessContext(value : Int64) : BOOL
  fun peek_message_w = PeekMessageW(msg : MSG*, hwnd : HWND, min : UINT, max : UINT, remove : UINT) : BOOL
  fun translate_message = TranslateMessage(msg : MSG*) : BOOL
  fun dispatch_message_w = DispatchMessageW(msg : MSG*) : LRESULT
  fun post_message_w = PostMessageW(hwnd : HWND, msg : UINT, w_param : WPARAM, l_param : LPARAM) : BOOL
  fun msg_wait_for_multiple_objects = MsgWaitForMultipleObjects(count : DWORD, handles : Void**, wait_all : BOOL,
                                                                milliseconds : DWORD, wake_mask : DWORD) : DWORD
  fun get_key_state = GetKeyState(vk : Int32) : Int16
  fun load_cursor_w = LoadCursorW(instance : HINSTANCE, name : Void*) : HCURSOR
  fun set_cursor = SetCursor(cursor : HCURSOR) : HCURSOR
  fun show_cursor = ShowCursor(show : BOOL) : Int32
  fun track_mouse_event = TrackMouseEvent(tme : TRACKMOUSEEVENT*) : BOOL
  fun open_clipboard = OpenClipboard(hwnd : HWND) : BOOL
  fun close_clipboard = CloseClipboard : BOOL
  fun empty_clipboard = EmptyClipboard : BOOL
  fun get_clipboard_data = GetClipboardData(format : UINT) : HGLOBAL
  fun set_clipboard_data = SetClipboardData(format : UINT, mem : HGLOBAL) : HGLOBAL
  fun global_alloc = GlobalAlloc(flags : UINT, bytes : LibC::SizeT) : HGLOBAL
  fun global_lock = GlobalLock(mem : HGLOBAL) : Void*
  fun global_unlock = GlobalUnlock(mem : HGLOBAL) : BOOL
  fun drag_accept_files = DragAcceptFiles(hwnd : HWND, accept : BOOL) : Void
  fun drag_query_file_w = DragQueryFileW(drop : HDROP, index : UINT, buf : UInt16*, size : UINT) : UINT
  fun drag_query_point = DragQueryPoint(drop : HDROP, pt : POINT*) : BOOL
  fun drag_finish = DragFinish(drop : HDROP) : Void
  fun get_dc = GetDC(hwnd : HWND) : HDC
  fun release_dc = ReleaseDC(hwnd : HWND, dc : HDC) : Int32
  fun choose_pixel_format = ChoosePixelFormat(dc : HDC, pfd : PIXELFORMATDESCRIPTOR*) : Int32
  fun set_pixel_format = SetPixelFormat(dc : HDC, format : Int32, pfd : PIXELFORMATDESCRIPTOR*) : BOOL
  fun swap_buffers = SwapBuffers(dc : HDC) : BOOL
  fun wgl_create_context = wglCreateContext(dc : HDC) : HGLRC
  fun wgl_delete_context = wglDeleteContext(ctx : HGLRC) : BOOL
  fun wgl_make_current = wglMakeCurrent(dc : HDC, ctx : HGLRC) : BOOL
  fun wgl_get_proc_address = wglGetProcAddress(name : UInt8*) : Void*
end
