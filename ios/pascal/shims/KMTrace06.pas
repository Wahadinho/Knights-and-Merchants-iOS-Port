unit KMTrace06;
{$mode delphi}
interface
implementation
procedure kam_trace(msg: PAnsiChar); cdecl; external 'c';
initialization
  kam_trace('KMTrace06: After KM_System & KM_FileIO');
end.
