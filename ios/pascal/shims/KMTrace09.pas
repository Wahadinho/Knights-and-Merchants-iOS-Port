unit KMTrace09;
{$mode delphi}
interface
implementation
procedure kam_trace(msg: PAnsiChar); cdecl; external 'c';
initialization
  kam_trace('KMTrace09: After KM_Main');
end.
