require "garnet-platform"
require "./garnet-platform-win32/keymap"
{% if flag?(:win32) %}
  require "./garnet-platform-win32/lib_win32"
  require "./garnet-platform-win32/window"
{% end %}
