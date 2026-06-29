{===============================================

 Delphi Big Pi — Computing Pi in Delphi
 https://github.com/jimmckeeth/DelphiPi

 Licensed under GNU General Public License v3.0 (GPLv3)
 Copyright © 2023-2026 by James McKeeth

 Uses Rudy's Big Numbers Library (BSD 2-Clause)
 https://github.com/TurboPack/RudysBigNumbers

================================================}
unit BigPiChudnovskyTests;

{$I TestConfig.inc}

interface

uses
  System.SysUtils,
  BigPiHashTestCaseProvider,
  DUnitX.TestFramework;

type
  [TestFixture]
  ChudnovskyPiTest = class
  public
    [Test(True)]
    [TestCaseProvider(TPiHashProvider)]
    procedure HashCheck(const Digits : Integer; const Hash: string);
    [Test]
    procedure CheckPiDigits;
    [Test]
    procedure CheckTauDigits;
  end;

implementation

uses
  IOUtils, BigPi, BigPi.Chudnovsky, Hash, BigPiTestsCommon;

const
  // Number of digits validated by the reference-file checks. Kept small while
  // MINIMALTESTS is defined so the build/test loop stays fast (see TestConfig.inc).
  CheckDigitCount = {$IFDEF MINIMALTESTS} 100 {$ELSE} 1000 {$ENDIF};

{ ChudnovskyPiTest }

procedure ChudnovskyPiTest.CheckPiDigits;
begin
  var calcPi := Chudnovsky(CheckDigitCount).ToString;
  var readPi := TFile.ReadAllText(TPath.Combine(TestDataFolder, PiReferenceFile));
  for var idx := 1 to Length(calcPi) do
     Assert.AreEqual(readPi[idx], calcPi[idx], Format('Incorrect Pi digit # %d with Chudnovsky: %s.', [idx, calcPi]));
end;

procedure ChudnovskyPiTest.CheckTauDigits;
begin
  var calcTau := Chudnovsky(TCircleConstant.Tau, CheckDigitCount).ToString;
  var readTau := TFile.ReadAllText(TPath.Combine(TestDataFolder, TauReferenceFile));
  for var idx := 1 to Length(calcTau) do
     Assert.AreEqual(readTau[idx], calcTau[idx], Format('Incorrect Tau digit # %d with Chudnovsky: %s.', [idx, calcTau]));
end;

procedure ChudnovskyPiTest.HashCheck(const Digits: Integer;  const Hash: string);
begin
  if digits > 5000 then
    Exit;

  var pi := Chudnovsky(Digits).ToString;

  Assert.AreEqual(Succ(Digits), Length(pi));

  var calcHash := THashMD5.GetHashString(pi);

  Assert.AreEqual(hash, calcHash, Format('Incorrect hash for %d digits with Chudnovsky. ', [digits]))
end;

initialization
  TDUnitX.RegisterTestFixture(ChudnovskyPiTest);

end.
