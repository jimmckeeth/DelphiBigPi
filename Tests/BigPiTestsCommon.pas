{===============================================

 Delphi Big Pi — Computing Pi in Delphi
 https://github.com/jimmckeeth/DelphiPi

 Licensed under GNU General Public License v3.0 (GPLv3)
 Copyright © 2023-2026 by James McKeeth

 Uses Rudy's Big Numbers Library (BSD 2-Clause)
 https://github.com/TurboPack/RudysBigNumbers

================================================}
unit BigPiTestsCommon;

interface

const
  TestDataFolder = '..\..\..\Tests\TestData\';
  /// Trusted reference digits of Pi (3.14159…).
  PiReferenceFile = 'pi-100k.txt';
  /// Trusted reference digits of Tau (6.28318…), derived as exactly 2 × Pi from
  /// PiReferenceFile. The final digit may differ by one from true Tau (doubling a
  /// truncated value); all tested digit counts are well within the exact range.
  TauReferenceFile = 'tau-100k.txt';

implementation

end.
