{===============================================

 Delphi Big Pi — Computing Pi in Delphi
 https://github.com/jimmckeeth/DelphiPi

 Licensed under GNU General Public License v3.0 (GPLv3)
 Copyright © 2023-2026 by James McKeeth

 Uses Rudy's Big Numbers Library (BSD 2-Clause)
 https://github.com/TurboPack/RudysBigNumbers

================================================}
program BigPiConsole;

{$APPTYPE CONSOLE}

{$R *.res}

uses
  System.SysUtils,
  Velthuis.BigIntegers,
  BigPi in 'BigPi.pas',
  BigPi.BBP in 'BigPi.BBP.pas';

// The circle constant to stream. The selection UI is intentionally left for the
// front-end work; the console defaults to Pi.
const
  Constant = TCircleConstant.Pi;
  Places   = 10000;

var
  FirstChunk: Boolean = True;

/// Streams digits to the console as they are produced, throttled for a visible
/// "spigot" effect. The first chunk gets the leading decimal point.
procedure WritelnCallBack(Chunk: TDigits);
begin
  var digits: string;
  if FirstChunk then
  begin
    digits := InsertDecimalPoint(DigitsToString(Chunk));
    FirstChunk := False;
  end
  else
    digits := DigitsToString(Chunk);

  // Slow down the output for demonstration purposes.
  for var i := Low(digits) to High(digits) do
  begin
    Write(digits[i]);
    Sleep(10);
  end;
end;

begin
  ReportMemoryLeaksOnShutdown := True;
  try
    BBPpi(Constant, Places, WritelnCallBack);
  except
    on E: Exception do
      Writeln(E.ClassName, ': ', E.Message);
  end;
  Write('Press [Enter]');
  Readln;
end.
