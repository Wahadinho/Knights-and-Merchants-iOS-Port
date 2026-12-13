unit KMTrace10;
{$mode delphi}
interface
implementation
procedure kam_trace(msg: PAnsiChar); cdecl; external 'c';
initialization
  kam_trace('KMTrace10: After KM_AndroidExports (ALL UNITS INIT OK!)');
end.
