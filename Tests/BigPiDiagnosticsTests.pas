{===============================================

 Delphi Big Pi — Computing Pi in Delphi
 https://github.com/jimmckeeth/DelphiPi

 Licensed under GNU General Public License v3.0 (GPLv3)
 Copyright © 2023-2026 by James McKeeth

 Uses Rudy's Big Numbers Library (BSD 2-Clause)
 https://github.com/TurboPack/RudysBigNumbers

================================================}
unit BigPiDiagnosticsTests;

{$I TestConfig.inc}

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  DiagnosticsTest = class
  public
    [Test]
    procedure ComparePiMatches;
    [Test]
    procedure CompareTauMatches;
    [Test]
    procedure HashOfPiMatchesKnownReference;
    [Test]
    procedure GenerateHashTableProducesRequestedCounts;
    [Test]
    procedure TimingIsNonNegative;
  end;

implementation

uses
  System.SysUtils, BigPi, BigPi.Diagnostics;

{ DiagnosticsTest }

procedure DiagnosticsTest.ComparePiMatches;
begin
  var cmp := CompareAlgorithms(TCircleConstant.Pi, 100);
  Assert.IsTrue(cmp.IsMatch,
    Format('Pi BBP vs Chudnovsky differ at %d (BBP=%s, Chud=%s)',
      [cmp.FirstMismatchIndex, cmp.BBPDigit, cmp.ChudnovskyDigit]));
end;

procedure DiagnosticsTest.CompareTauMatches;
begin
  var cmp := CompareAlgorithms(TCircleConstant.Tau, 100);
  Assert.IsTrue(cmp.IsMatch,
    Format('Tau BBP vs Chudnovsky differ at %d (BBP=%s, Chud=%s)',
      [cmp.FirstMismatchIndex, cmp.BBPDigit, cmp.ChudnovskyDigit]));
end;

procedure DiagnosticsTest.HashOfPiMatchesKnownReference;
begin
  // Known MD5 of the first 100 digits of Pi via BBP (from the reference table).
  var h := HashOf(TPiAlgorithm.BBP, TCircleConstant.Pi, 100);
  Assert.AreEqual(UInt64(100), h.Digits);
  Assert.AreEqual('656c1ee50d1fa9de3b77d72b22641ceb', h.Hash);
end;

procedure DiagnosticsTest.GenerateHashTableProducesRequestedCounts;
begin
  var table := GenerateHashTable(TPiAlgorithm.Chudnovsky, TCircleConstant.Pi, [100, 200]);
  Assert.AreEqual(2, Length(table));
  Assert.AreEqual(UInt64(100), table[0].Digits);
  Assert.AreEqual(UInt64(200), table[1].Digits);
  Assert.IsFalse(table[0].Hash.IsEmpty);
end;

procedure DiagnosticsTest.TimingIsNonNegative;
begin
  Assert.IsTrue(TimeComputation(TPiAlgorithm.BBP, TCircleConstant.Pi, 50) >= 0);
end;

initialization
  TDUnitX.RegisterTestFixture(DiagnosticsTest);

end.
