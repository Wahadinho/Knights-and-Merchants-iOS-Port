unit KMTrace08;
{$mode delphi}
interface
implementation
procedure kam_trace(msg: PAnsiChar); cdecl; external 'c';
initialization
  kam_trace('KMTrace08: After KM_Render & GUI');
end.
