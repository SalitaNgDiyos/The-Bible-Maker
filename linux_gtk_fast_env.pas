{ SPDX-License-Identifier: AGPL-3.0-or-later
  Copyright (C) 2026 Edmund P. Valdez

  Sets Linux GTK2/GIO environment defaults before LCL Interfaces calls gtk_init
  so the first Open/Save file chooser dialog does not freeze waiting on GVfs
  network/volume-monitor or AT-SPI2 D-Bus timeouts on KDE Plasma and Debian. }
unit linux_gtk_fast_env;

{$mode objfpc}{$H+}

interface

implementation

{$IFDEF LINUX}
uses
  ctypes;

function c_setenv(AName, AValue: PChar; AOverwrite: cint): cint; cdecl;
  external 'c' name 'setenv';

initialization
  { overwrite=0 preserves any value explicitly set by the user in their shell }
  c_setenv('GIO_USE_VFS', 'local', 0);
  c_setenv('GIO_USE_VOLUME_MONITOR', 'unix', 0);
  c_setenv('NO_AT_BRIDGE', '1', 0);
{$ENDIF}

end.
