unit KMTrace07;
{$mode delphi}
interface
implementation
procedure kam_trace(msg: PAnsiChar); cdecl; external 'c';
initialization
  kam_trace('KMTrace07: After KM_Sound & KM_Music');
end.
