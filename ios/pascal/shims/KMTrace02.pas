unit KMTrace02;
{$mode delphi}
interface
implementation
procedure kam_trace(msg: PAnsiChar); cdecl; external 'c';
initialization
  kam_trace('KMTrace02: After KM_AndroidHeap');
end.
