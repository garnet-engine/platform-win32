# garnet-platform-win32

First-party native Windows Win32 implementation of the `garnet-platform`
desktop windowing contract (`Garnet::Platform::Win32Window` and
`Garnet::Platform::Win32Host`).

Links only standard Windows system DLLs (`user32`, `gdi32`, `shell32`,
`kernel32`, `opengl32`) with zero external C libraries. Exports `HWND` and
`HINSTANCE` for Direct3D 12 and Vulkan (`VK_KHR_win32_surface`), and creates
OpenGL 3.3 Core contexts via WGL (`wglCreateContextAttribsARB`) when requested.
