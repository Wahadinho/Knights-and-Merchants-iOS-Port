unit KMTrace05;
{$mode delphi}
interface
implementation
procedure kam_trace(msg: PAnsiChar); cdecl; external 'c';
initialization
  kam_trace('KMTrace05: After dglOpenGL & openal');
end.
