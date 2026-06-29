{===============================================

 Delphi Big Pi — Computing Pi in Delphi
 https://github.com/jimmckeeth/DelphiPi

 Licensed under GNU General Public License v3.0 (GPLv3)
 Copyright © 2023-2026 by James McKeeth

 Uses Rudy's Big Numbers Library (BSD 2-Clause)
 https://github.com/TurboPack/RudysBigNumbers

================================================}
unit BBPpiTests;

{$I TestConfig.inc}

interface

uses
  System.SysUtils,
  BigPiHashTestCaseProvider,
  DUnitX.TestFramework;

type
  [TestFixture]
  BBPpiTest = class
  public
    [Test(True)]
    [TestCaseProvider(TPiHashProvider)]
    procedure HashCheck(const Digits : Integer; const Hash: string);
    [Test]
    procedure CheckPiDigits;
    [Test]
    procedure CheckTauDigits;
    [Test]
    procedure CompareCallbackToResult;
    [Test]
    procedure CompareTauCallbackToResult;
  end;

implementation

uses
  IOUtils, BigPi, BigPi.BBP, Hash, BigPiTestsCommon;

const
  // Number of digits validated by the reference-file checks. Kept small while
  // MINIMALTESTS is defined so the build/test loop stays fast (see TestConfig.inc).
  CheckDigitCount = {$IFDEF MINIMALTESTS} 100 {$ELSE} 1000 {$ENDIF};

{ BBPpiTest }

procedure BBPpiTest.CheckPiDigits;
begin
  var calcPi := InsertDecimalPoint(BBPpi(CheckDigitCount).ToString);
  var readPi := TFile.ReadAllText(TPath.Combine(TestDataFolder, PiReferenceFile));
  for var idx := 1 to Length(calcPi) do
     Assert.AreEqual(readPi[idx], calcPi[idx], Format('Incorrect Pi digit # %d with BBPpi: %s', [idx, calcPi]));
end;

procedure BBPpiTest.CheckTauDigits;
begin
  var calcTau := InsertDecimalPoint(BBPpi(TCircleConstant.Tau, CheckDigitCount).ToString);
  var readTau := TFile.ReadAllText(TPath.Combine(TestDataFolder, TauReferenceFile));
  for var idx := 1 to Length(calcTau) do
     Assert.AreEqual(readTau[idx], calcTau[idx], Format('Incorrect Tau digit # %d with BBPpi: %s', [idx, calcTau]));
end;

procedure BBPpiTest.CompareCallbackToResult;
begin
  var CallBackString := '';
  var CallBackStringBuilder: TChunkCallBack := procedure(Chunk: TDigits)
  begin
    CallBackString := CallBackString + DigitsToString(Chunk);
  end;

  var calcPi := BBPpi(100, CallBackStringBuilder).ToString;
  Assert.AreEqual(calcPi, CallBackString);
end;

procedure BBPpiTest.CompareTauCallbackToResult;
begin
  var CallBackString := '';
  var CallBackStringBuilder: TChunkCallBack := procedure(Chunk: TDigits)
  begin
    CallBackString := CallBackString + DigitsToString(Chunk);
  end;

  var calcTau := BBPpi(TCircleConstant.Tau, 100, CallBackStringBuilder).ToString;
  Assert.AreEqual(calcTau, CallBackString);
end;

procedure BBPpiTest.HashCheck(const Digits: Integer; const Hash: string);
begin
  if digits > 10000 then
    Exit;

  var pi := InsertDecimalPoint(BBPpi(Digits).ToString);
  // one more digit for the decimal point
  var expectedLength := Succ(Digits);
  var actualLength := Length(pi);

  Assert.AreEqual(expectedLength, actualLength,
    Format('For %d digits, was expecting one more for the decimal, ' +
     'but received %d.', [digits, actualLength]));

  var calcHash := THashMD5.GetHashString(pi);

  Assert.AreEqual(hash, calcHash,
    Format('Incorrect hash for %d digits with BBPpi. ', [digits]))
end;

end.
