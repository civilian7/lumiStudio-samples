# SimpleLedger 상세 설계서

소규모 자영업자가 국세청 고시 서식대로 간편장부를 쓰고, 종합소득세 신고에 붙이는 서식까지 만드는 Windows 프로그램입니다. 자료는 SQLite 3 파일 하나에 담습니다.

- 기준 자료: 2026년 12월 22일에 받은 국세청 안내, 고시, 법령 서식 (15절)
- 구현: Lumi(Object Pascal), 이 폴더의 `src/`
- 판: 0.1.0, 스키마 11판

## 1. 범위

### 하는 일

- 간편장부 기록: 수입, 비용, 사업용 자산의 매입과 매도, 재고, 비고(증빙)
- 사업용 자산대장과 감가상각비(정액법, 정률법)
- 반복 거래, 여러 거래 한꺼번에 고치기와 지우기, 증빙 파일 첨부
- 거래처 관리, 엑셀 올리기와 내려받기
- 카드 문자와 은행 거래내역을 받아 확인한 뒤 거래로 적기([import-design.md](import-design.md))
- 영수증 사진을 AI로 읽어 거래로 적기. 처음에는 꺼져 있고, 켠 사람이 "읽기"를 누를 때만 사진이 나갑니다([receipt-design.md](receipt-design.md))
- 현황과 집계: 거래유형별, 월·분기·반기·연별, 부가가치세, 법정 증빙이 없는 거래, 월별 손익, 작년 대비, 계정별 원장과 거래처별 원장
- 장부와 표를 묶어 인쇄하거나 PDF와 엑셀로 저장
- 자금계획: 앞으로 들어올 돈과 나갈 돈, 돈이 모자라는 날, 외상을 갚은 기록과 외상 잔액. 카드대금, 카드 매출 입금, 세금, 예상 매출을 저절로 셈하는 것은 아직 없습니다([cash-plan-design.md](cash-plan-design.md))
- 신고서식: 간편장부소득금액계산서(별지 제74호서식), 총수입금액 및 필요경비명세서(부표), 감가상각비 조정명세서(정률법, 정액법)와 합계표
- 신고 전 점검, 연도 마감, 백업, PIN으로 장부 보호

### 하지 않는 일

| 빠진 것 | 까닭과 대신 할 일 |
|---|---|
| 홈택스 전자신고 파일 | 공개된 제출 규격이 없습니다. 서식의 숫자를 보고 홈택스에 입력합니다. |
| 신고할 종합소득세 세액 | 사업소득 밖의 자료가 필요합니다. 신고서식은 ㉒ 해당 연도 소득금액까지이고, 세액은 비교용으로 어림합니다(7.4절). |
| 세무조정 금액의 자동 판단 | 조정할 금액은 사용자가 사유와 함께 입력합니다. 점검이 의심 가는 거래를 알려 줍니다. |
| 기부금명세서, 기업업무추진비 조정명세서 | 필요한지 알려 주기만 합니다. 서식은 따로 써야 합니다. |
| 영수증수취명세서 서식 | 대상 거래의 목록은 뽑아 줍니다. 서식에는 옮겨 적어야 합니다. |
| 결손금의 이월 계산 | 그해 결손금만 보여 줍니다. |
| 증빙 원본 보관 | 사진이나 PDF를 거래에 붙일 수 있지만, 원본은 따로 보관해야 합니다. |
| 특별상각, 의제상각, 상각부인액 | 한도를 넘는 상각을 입력할 수 없으므로 부인액은 생기지 않습니다. 나머지는 지원하지 않습니다. |

출력하는 신고서식은 줄 번호, 이름, 계산이 법정 서식과 같습니다. 칸 모양까지 같은 용지는 아닙니다.

## 2. 국세청 요건 추적표

"고시"는 간편장부 고시(국세청고시 제2024-19호) 별표, "프로그램"은 국세청이 나눠 주는 간편장부 프로그램 3.6입니다. "시험"은 `tests/EngineTest.fpr`의 절차이고, "화면"은 사람이 화면으로 확인할 항목입니다.

| # | 요건 | 출처 | 구현 | 시험 |
|---|---|---|---|---|
| R1 | 일자, 계정과목, 거래내용, 거래처, 수입, 비용, 자산 증감, 비고의 8개 항목 | 고시 | `LedgerSheet`, `entry` | TestSheets |
| R2 | 거래일 순으로, 외상도 발생한 날에 기록 | 고시 | `entry_date, id` 정렬, `payment` | 화면 |
| R3 | 하루 평균 매출이 50건 이상이면 하루 합계로 기재 | 고시 | `sales_count`, 점검 `daily-total` | 화면 |
| R4 | 비용과 매입은 거래마다 기록 | 고시 | 합계 건수는 매출에만 허용(CHECK) | 화면 |
| R5 | 공급가액과 부가세를 나누고, 나누기 어려우면 1.1로 나눔 | 고시 | `UsualVat`, `SplitGross`, 합계금액 입력 | TestPlain |
| R6 | 간이과세자는 공급대가, 면세사업자는 총액 | 고시 | `vat_period`, 부가세 입력 거부 | TestRules |
| R7 | 비고에 증빙 종류와 결제 방법 | 고시 | `evidence`, `payment`, `RemarkOf` | 화면 |
| R8 | 자산의 매각과 폐기는 붉은색 또는 △ | 고시 | △와 붉은색을 함께 사용 | 화면 |
| R9 | 자산 금액에 부대비용과 자본적 지출 포함 | 고시 | `ImproveAsset` | TestRules |
| R10 | 과세기간 시작일과 종료일의 재고. 적지 않으면 기초와 기말을 같게 봄 | 고시 | `inventory`, `EffectiveInventory` | TestMaker |
| R11 | 소득별, 사업장별로 장부를 따로 작성 | 고시 | `ledger`의 UNIQUE(사업장, 소득 종류) | TestChecks |
| R12 | 수입 2종, 비용 19종, 자산 증감 계정 | 부표, 프로그램 | `Ledger.Types`의 계정표 | TestWholesaler, TestMaker |
| R13 | 매출원가와 제조비용 계산 | 부표 ⑭~㉔ | `ExpenseStatementOf` | TestWholesaler, TestMaker |
| R14 | 별지 제74호 ⑪~㉒ | 제74호 | `IncomeStatementOf` | TestManual 외 2건 |
| R15 | 임대소득과 그 합계를 먼저, 사업소득과 그 합계를 다음에 | 부표 작성방법 | `FormColumns` | TestChecks |
| R16 | 감가상각비 한도, 월할, 5% 잔액, 비망가액 | 시행령 62~71조 | `Ledger.Depreciation` | TestDepreciation |
| R17 | 감가상각비 조정명세서 | 고시, 프로그램 | `DepreciationSheet` | TestWholesaler |
| R18 | 간편장부 대상자 판정과 복수 업종 환산 | 시행령 208조 | `EligibilityOf` | TestChecks |
| R19 | 건당 3만원 초과 거래의 법정 증빙 | 소득세법 160조의2 | 점검 `evidence`, `ReceiptSheet` | TestChecks |
| R20 | 기업업무추진비의 증빙과 한도 | 부표 작성방법, 작성사례 | 점검 `entertainment-*` | TestChecks |
| R21 | 장부와 증빙 5년 보존 | 국세기본법 85조의3 | `KeepUntil`, 자료를 지우지 않음 | TestChecks |
| R22 | 결손금 안내 | 국세청 안내 | 점검 `loss` | TestChecks |
| P1 | 내 정보 관리 | 프로그램 | `BookListForm`, `BusinessForm`. 개인정보는 받지 않음(4.1절) | 화면 |
| P2 | 거래처 등록, 수정, 삭제, 엑셀 올리기 | 프로그램 | `PartnerForm`, `ImportPartners` | TestRules, TestImport |
| P3 | 장부 입력, 수정, 삭제, 복사 입력 | 프로그램 | `EntryForm`, 간편장부 탭 | 화면 |
| P4 | 장부 엑셀 올리기와 처리결과 열 | 프로그램 | `ImportEntries` | TestImport |
| P5 | 거래유형별 현황, 유형별·기간별 집계 | 프로그램 | `AccountSheet`, `PeriodSheet` | TestSheets |
| P6 | 자산대장과 상각비 반영 | 프로그램 | `AssetSheet`, `BookDepreciation` | TestRules |
| P7 | 재고와 세무조정 입력 | 프로그램 | `YearForm` | 화면 |
| D1 | 현황을 한눈에 보는 대시보드 | 사용자 요청(국세청 요건 아님) | `Ledger.Dashboard`, 현황판 탭 | TestDashboard, 화면 |
| P8 | 인쇄와 엑셀 저장 | 프로그램 | `Ledger.Printing`, `ExportSheets` | TestSheets, 화면 |

국세청 프로그램에 있는 기능 중 도움말 화면만 없습니다.

## 3. 구조

```
src/
  SimpleLedger.fpr         프로그램
  MainForm                 사이드바, 장부와 연도 선택, 여닫는 탭 열
  EntryForm AssetForm DealForm PartnerForm
  PasteForm StatementForm SourceForm
  ColumnForm RuleForm                      받은 내역의 대화상자
  PinWindows                               장부 열기, 장부 보호
  BookListForm BusinessForm YearForm       대화상자
  DayOffForm                               휴일과 세무일정
  AccountsForm AccountForm                 계정과목
  IndustryForm                             업종코드 찾기
  CashItemForm CashLineForm CashBalanceForm
  CashSettingForm CreditForm               자금계획과 외상
  Ledger.Dialogs           대화상자 공통, 표를 그리드에 보이기
  PhoneForm                휴대폰에서 받기(QR 코드)
  Ledger.Pasting           클립보드의 사진
  Ledger.Charts            현황판과 자금계획의 차트와 색
  Ledger.Printing          표를 종이에 나누어 그리기
  engine/                  화면을 모르는 층
    Ledger.Types           계정, 레코드, 금액·날짜·사업자번호, TSheet
    Ledger.Readings        영수증에서 읽은 값
    Ledger.ReceiptReader   Claude에게 영수증을 읽게 하기
    Ledger.Receipts        기다리는 영수증, 거래 초안과 짝, 확정과 되돌리기
    Ledger.PhoneLink       휴대폰 브라우저에서 사진 받기
    phone.html             휴대폰에 보이는 화면(앱의 자원으로 들어감)
    Ledger.Schema          SQLite 스키마(판별 문장 목록)
    Ledger.Store           파일 열기, 규칙을 지키는 읽기와 쓰기
    Ledger.Accounts        사용자가 더한 세부 계정, 고를 계정의 목록
    Ledger.Depreciation    상각률과 한도(순수 함수)
    Ledger.Reports         장부, 집계, 신고서식을 TSheet로
    Ledger.Checks          신고 전 점검, 대상자 판정
    Ledger.DaysOff         공휴일, 휴무일, 업무일 계산
    Ledger.IncomeTax       신고 방법별 세금 비교
    Ledger.Industries      국세청 업종코드 1,542개의 이름, 설명, 경비율, 간편장부 기준
    industries.txt         위의 자료(앱의 자원으로 들어감)
    Ledger.TaxDays         국세청 세무일정 가져오기와 고르기
    Ledger.Dashboard       현황판의 숫자와 신고 기한
    Ledger.Credits         외상의 남은 금액과 갚은 기록
    Ledger.CashPlan        지금 있는 돈, 앞으로의 돈, 모자라는 날
    Ledger.Exchange        엑셀
    Ledger.Messages        카드 문자 해석
    Ledger.Statements      은행 거래내역 파일 읽기
    Ledger.Inbox           받은 내역: 중복, 규칙, 확정과 제외
    Ledger.Matching        받은 내역의 짝 찾기와 제안
tests/EngineTest.fpr       engine 시험(콘솔)
tests/InboxTests.pas       문자, 은행 파일, 받은 내역의 시험
tests/ReceiptTests.pas     영수증에서 거래까지의 시험
tests/ReaderTests.pas      영수증 읽기의 시험(가짜 답)
tests/CashTests.pas        자금계획과 외상의 시험
tests/CaseBooks.pas        국세청 작성사례 13개 업종의 거래와 신고서식 금액
tools/gen_industries.py    국세청 파일로 industries.txt 만들기
tools/gen_icon.py          앱 아이콘 src/SimpleLedger.ico 그리기
practice/PracticeBooks.fpr 작성사례를 연습용 장부로 만드는 도구(콘솔)
```

- **쓰기는 한 곳으로:** 화면과 엑셀 올리기가 모두 `TLedgerStore`로 씁니다. 같은 규칙이 어디서나 적용됩니다.
- **표도 한 종류로:** 모든 출력물은 `TSheet`입니다. 화면, 인쇄, 엑셀이 같은 표를 쓰므로 숫자가 서로 다를 수 없습니다.
- **오류:** 규칙을 어기면 `ELedgerError`입니다. 메시지를 사용자에게 그대로 보이고 대화상자는 열어 둡니다.

## 4. 자료 설계

### 4.1 원칙

- 금액은 원 단위 정수(INTEGER, 64비트)입니다. 실수를 쓰지 않아 합계가 1원도 틀어지지 않습니다.
- 날짜는 `YYYY-MM-DD` 글자(TEXT)입니다. 글자 순서가 날짜 순서와 같습니다. `CHECK (x = date(x))`가 없는 날짜를 막습니다.
- 열거값은 0부터의 정수입니다. 값의 뜻은 4.3절에 있고, 순서를 바꾸면 안 됩니다.
- `PRAGMA foreign_keys`는 연결마다 켜고, 켜졌는지 확인합니다.
- 합계와 서식의 값은 저장하지 않고 매번 계산합니다. 감가상각비만 예외로, 장부에 적은 금액과 그때의 한도를 남깁니다.

- 개인정보는 장부에 필요한 것만 받습니다. 성명, 생년월일, 전화번호, 휴대전화, 집 주소는 신고서식의 맨 위 칸(①~④)에만 쓰이므로 받지 않습니다. 서식에는 빈칸으로 나오고 손으로 적습니다. 사업자등록번호와 사업장 소재지는 적지 않아도 됩니다. 거래처의 연락처도 받지 않습니다. 연락처 열이 있는 엑셀을 올리면 그 열은 건너뜁니다.

### 4.2 관계

```
holiday                      직접 더한 공휴일(4판)
business 1─n vat_period      과세유형 이력
business 1─n shop_week, shop_days   정기 휴무와 따로 정한 날(4판)
business 1─2 ledger          장부: 임대(30), 사업(40)
account  1─n sub_account     사용자가 더한 세부 계정(9판)
ledger   1─n entry n─1 account
                   n─0..1 sub_account
                   n─0..1 partner
                   n─0..1 asset
ledger   1─n asset 1─n depreciation 1─1 entry
ledger   1─n source 1─n received n─n entry        받은 내역(2판)
ledger   1─n rule                                 이름별로 기억한 처리(2판)
ledger   1─n inventory, adjustment, prior_revenue, closed_year   연도별
```

### 4.3 열거값

| 열 | 값 |
|---|---|
| `entry.kind`, `account.kind` | 0 수입, 1 비용, 2 자산 매입, 3 자산 매도 |
| `vat_period.vat_type` | 0 일반과세자, 1 간이과세자, 2 면세사업자 |
| `entry.evidence` | 0 세금계산서, 1 계산서, 2 신용카드, 3 현금영수증, 4 간이영수증, 5 기타 |
| `entry.payment` | 0 현금, 1 외상, 2 카드, 3 계좌이체 |
| `asset.kind` | 0 건물 및 구축물, 1 차량운반구, 2 비품, 3 기계장치, 4 무형자산, 5 토지, 6 기타 |
| `asset.method` | 0 상각 안 함, 1 정액법, 2 정률법 |
| `adjustment.kind` | 0 ⑫, 1 ⑬, 2 ⑯, 3 ⑰, 4 ⑳, 5 ㉑ |
| `ledger.scale_group` | 0 가군(3억원), 1 나군(1억 5천만원), 2 다군(7천 5백만원) |

### 4.4 표에서 눈여겨볼 점

- **vat_period**: 과세유형이 해 중간에 바뀌어도 그 전 거래의 부가세는 그대로입니다. 거래일로 유형을 찾습니다.
- **entry.partner_name**: 거래 당시의 상호입니다. 거래처의 상호를 나중에 고쳐도 옛 장부는 바뀌지 않습니다. 등록하지 않은 거래처도 이름만으로 적을 수 있습니다.
- **entry.asset_id**: 자산의 구입, 자본적 지출, 처분, 감가상각비 줄에 있습니다. 이 줄은 자산대장에서만 고칩니다.
- **entry.account_code와 sub_id**: 세부 계정으로 적은 거래도 `account_code`는 상위 계정입니다. 신고서식, 점검, 감가상각은 `account_code`만 봅니다.
- **entry.amount**: 반품과 환불은 음수로 적습니다. 0원은 자산 폐기에만 허용합니다.
- **asset.opening_year**: 장부를 쓰기 전에 산 자산입니다. 구입 거래를 만들지 않고, 전년도 말까지의 누계액에서 시작합니다.
- **inventory의 NULL**: 세지 않았다는 뜻이고 0원과 다릅니다.
- **closed_year**: 마감한 해입니다. 트리거가 그해의 거래, 재고, 세무조정 변경을 막습니다.

### 4.5 DDL (스키마 1판)

2판과 3판이 더하는 표와 열은 [import-design.md](import-design.md) 9절에 있습니다. 4판은 `holiday`, `shop_week`, `shop_days`와 `business.closed_on_holidays`를 더합니다(5.3절). 5판은 `taxpayer`를 지웁니다. 전에 적은 성명, 생년월일, 주소, 전화번호도 함께 지워집니다. 7판은 `tax_plan`을 더합니다(7.4절). 8판은 `recurring`, `recurring_done`(5.5절)과 `attachment`(5.6절)를 더합니다. 6판은 `tax_day`와 `business.withholding`을 더하고(5.4절) `partner.phone`을 지웁니다.

`Ledger.Schema.pas`에서 뽑은 전체 문장입니다.

```sql
CREATE TABLE taxpayer (
  id          INTEGER PRIMARY KEY CHECK (id = 1),
  full_name   TEXT NOT NULL DEFAULT '',
  birth_date  TEXT NOT NULL DEFAULT '',
  address     TEXT NOT NULL DEFAULT '',
  phone       TEXT NOT NULL DEFAULT '',
  mobile      TEXT NOT NULL DEFAULT '');

INSERT INTO taxpayer (id) VALUES (1);

CREATE TABLE business (
  id             INTEGER PRIMARY KEY,
  trade_name     TEXT NOT NULL CHECK (trade_name <> ''),
  reg_no         TEXT NOT NULL DEFAULT '',
  address        TEXT NOT NULL DEFAULT '',
  opened_on      TEXT NOT NULL CHECK (opened_on = date(opened_on)),
  closed_on      TEXT CHECK (closed_on IS NULL OR closed_on = date(closed_on)),
  small_business INTEGER NOT NULL DEFAULT 1 CHECK (small_business IN (0, 1)),
  CHECK (closed_on IS NULL OR closed_on >= opened_on));

CREATE TABLE vat_period (
  business_id INTEGER NOT NULL REFERENCES business (id) ON DELETE CASCADE,
  valid_from  TEXT NOT NULL CHECK (valid_from = date(valid_from)),
  vat_type    INTEGER NOT NULL CHECK (vat_type BETWEEN 0 AND 2),
  PRIMARY KEY (business_id, valid_from)) WITHOUT ROWID;

CREATE TABLE ledger (
  id            INTEGER PRIMARY KEY,
  business_id   INTEGER NOT NULL REFERENCES business (id) ON DELETE RESTRICT,
  income_type   INTEGER NOT NULL CHECK (income_type IN (30, 40)),
  industry      TEXT NOT NULL DEFAULT '',
  industry_code TEXT NOT NULL DEFAULT '',
  scale_group   INTEGER NOT NULL DEFAULT 0 CHECK (scale_group BETWEEN 0 AND 2),
  professional  INTEGER NOT NULL DEFAULT 0 CHECK (professional IN (0, 1)),
  UNIQUE (business_id, income_type));

CREATE TABLE account (
  code      TEXT PRIMARY KEY,
  kind      INTEGER NOT NULL CHECK (kind BETWEEN 0 AND 3),
  caption   TEXT NOT NULL,
  form_line INTEGER NOT NULL,
  position  INTEGER NOT NULL) WITHOUT ROWID;

CREATE TABLE partner (
  id     INTEGER PRIMARY KEY,
  name   TEXT NOT NULL UNIQUE CHECK (name <> ''),
  reg_no TEXT NOT NULL DEFAULT '',
  phone  TEXT NOT NULL DEFAULT '');

CREATE UNIQUE INDEX partner_reg_no ON partner (reg_no) WHERE reg_no <> '';

CREATE TABLE asset (
  id                  INTEGER PRIMARY KEY,
  ledger_id           INTEGER NOT NULL REFERENCES ledger (id) ON DELETE RESTRICT,
  kind                INTEGER NOT NULL CHECK (kind BETWEEN 0 AND 6),
  name                TEXT NOT NULL CHECK (name <> ''),
  acquired_on         TEXT NOT NULL CHECK (acquired_on = date(acquired_on)),
  cost                INTEGER NOT NULL CHECK (cost > 0),
  method              INTEGER NOT NULL CHECK (method BETWEEN 0 AND 2),
  life_years          INTEGER NOT NULL CHECK (life_years = 0 OR life_years BETWEEN 2 AND 60),
  opening_year        INTEGER NOT NULL DEFAULT 0,
  opening_accumulated INTEGER NOT NULL DEFAULT 0 CHECK (opening_accumulated BETWEEN 0 AND cost),
  disposed_on         TEXT CHECK (disposed_on IS NULL OR disposed_on = date(disposed_on)),
  disposed_amount     INTEGER NOT NULL DEFAULT 0 CHECK (disposed_amount >= 0),
  CHECK (disposed_on IS NULL OR disposed_on >= acquired_on),
  CHECK ((method = 0) = (life_years = 0)),
  UNIQUE (ledger_id, name));

CREATE TABLE entry (
  id           INTEGER PRIMARY KEY,
  ledger_id    INTEGER NOT NULL REFERENCES ledger (id) ON DELETE RESTRICT,
  entry_date   TEXT NOT NULL CHECK (entry_date = date(entry_date)),
  kind         INTEGER NOT NULL CHECK (kind BETWEEN 0 AND 3),
  account_code TEXT NOT NULL REFERENCES account (code),
  description  TEXT NOT NULL CHECK (description <> ''),
  partner_id   INTEGER REFERENCES partner (id) ON DELETE RESTRICT,
  partner_name TEXT NOT NULL DEFAULT '',
  amount       INTEGER NOT NULL,
  vat          INTEGER NOT NULL DEFAULT 0,
  evidence     INTEGER NOT NULL CHECK (evidence BETWEEN 0 AND 5),
  payment      INTEGER NOT NULL CHECK (payment BETWEEN 0 AND 3),
  sales_count  INTEGER NOT NULL DEFAULT 0 CHECK (sales_count >= 0),
  memo         TEXT NOT NULL DEFAULT '',
  asset_id     INTEGER REFERENCES asset (id) ON DELETE RESTRICT,
  created_at   TEXT NOT NULL DEFAULT (datetime('now', 'localtime')),
  changed_at   TEXT NOT NULL DEFAULT (datetime('now', 'localtime')),
  CHECK (amount <> 0 OR kind = 3),
  CHECK (vat = 0 OR (vat > 0) = (amount > 0)),
  CHECK (asset_id IS NOT NULL OR (kind < 2 AND account_code <> 'depreciation')),
  CHECK (sales_count = 0 OR account_code = 'sales'));

CREATE INDEX entry_by_day ON entry (ledger_id, entry_date, id);

CREATE INDEX entry_by_account ON entry (ledger_id, account_code, entry_date);

CREATE INDEX entry_by_asset ON entry (asset_id) WHERE asset_id IS NOT NULL;

CREATE INDEX entry_by_partner ON entry (partner_id) WHERE partner_id IS NOT NULL;

CREATE TABLE depreciation (
  asset_id     INTEGER NOT NULL REFERENCES asset (id) ON DELETE RESTRICT,
  year         INTEGER NOT NULL,
  calculated   INTEGER NOT NULL CHECK (calculated >= 0),
  limit_amount INTEGER NOT NULL CHECK (limit_amount >= 0),
  amount       INTEGER NOT NULL CHECK (amount > 0 AND amount <= limit_amount),
  entry_id     INTEGER NOT NULL UNIQUE REFERENCES entry (id) ON DELETE RESTRICT,
  PRIMARY KEY (asset_id, year)) WITHOUT ROWID;

CREATE TABLE inventory (
  ledger_id        INTEGER NOT NULL REFERENCES ledger (id) ON DELETE CASCADE,
  year             INTEGER NOT NULL,
  goods_opening    INTEGER CHECK (goods_opening >= 0),
  goods_closing    INTEGER CHECK (goods_closing >= 0),
  material_opening INTEGER CHECK (material_opening >= 0),
  material_closing INTEGER CHECK (material_closing >= 0),
  PRIMARY KEY (ledger_id, year)) WITHOUT ROWID;

CREATE TABLE adjustment (
  id        INTEGER PRIMARY KEY,
  ledger_id INTEGER NOT NULL REFERENCES ledger (id) ON DELETE CASCADE,
  year      INTEGER NOT NULL,
  kind      INTEGER NOT NULL CHECK (kind BETWEEN 0 AND 5),
  reason    TEXT NOT NULL CHECK (reason <> ''),
  amount    INTEGER NOT NULL CHECK (amount > 0));

CREATE INDEX adjustment_by_year ON adjustment (ledger_id, year, kind);

CREATE TABLE prior_revenue (
  ledger_id INTEGER NOT NULL REFERENCES ledger (id) ON DELETE CASCADE,
  year      INTEGER NOT NULL,
  amount    INTEGER NOT NULL CHECK (amount >= 0),
  PRIMARY KEY (ledger_id, year)) WITHOUT ROWID;

CREATE TABLE closed_year (
  ledger_id INTEGER NOT NULL REFERENCES ledger (id) ON DELETE CASCADE,
  year      INTEGER NOT NULL,
  closed_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime')),
  PRIMARY KEY (ledger_id, year)) WITHOUT ROWID;

CREATE TRIGGER entry_insert_closed BEFORE INSERT ON entry
WHEN EXISTS (SELECT 1 FROM closed_year c WHERE c.ledger_id = NEW.ledger_id
  AND c.year = CAST(substr(NEW.entry_date, 1, 4) AS INTEGER))
BEGIN SELECT RAISE(ABORT, 'YEAR_CLOSED'); END;

CREATE TRIGGER entry_update_closed BEFORE UPDATE ON entry
WHEN EXISTS (SELECT 1 FROM closed_year c WHERE c.ledger_id IN (OLD.ledger_id, NEW.ledger_id)
  AND c.year IN (CAST(substr(OLD.entry_date, 1, 4) AS INTEGER), CAST(substr(NEW.entry_date, 1, 4) AS INTEGER)))
BEGIN SELECT RAISE(ABORT, 'YEAR_CLOSED'); END;

CREATE TRIGGER entry_delete_closed BEFORE DELETE ON entry
WHEN EXISTS (SELECT 1 FROM closed_year c WHERE c.ledger_id = OLD.ledger_id
  AND c.year = CAST(substr(OLD.entry_date, 1, 4) AS INTEGER))
BEGIN SELECT RAISE(ABORT, 'YEAR_CLOSED'); END;

CREATE TRIGGER inventory_insert_closed BEFORE INSERT ON inventory
WHEN EXISTS (SELECT 1 FROM closed_year c WHERE c.ledger_id = NEW.ledger_id AND c.year = NEW.year)
BEGIN SELECT RAISE(ABORT, 'YEAR_CLOSED'); END;

CREATE TRIGGER inventory_update_closed BEFORE UPDATE ON inventory
WHEN EXISTS (SELECT 1 FROM closed_year c WHERE c.ledger_id = OLD.ledger_id AND c.year IN (OLD.year, NEW.year))
BEGIN SELECT RAISE(ABORT, 'YEAR_CLOSED'); END;

CREATE TRIGGER adjustment_insert_closed BEFORE INSERT ON adjustment
WHEN EXISTS (SELECT 1 FROM closed_year c WHERE c.ledger_id = NEW.ledger_id AND c.year = NEW.year)
BEGIN SELECT RAISE(ABORT, 'YEAR_CLOSED'); END;

CREATE TRIGGER adjustment_delete_closed BEFORE DELETE ON adjustment
WHEN EXISTS (SELECT 1 FROM closed_year c WHERE c.ledger_id = OLD.ledger_id AND c.year = OLD.year)
BEGIN SELECT RAISE(ABORT, 'YEAR_CLOSED'); END;

CREATE VIEW account_year AS
SELECT ledger_id, CAST(substr(entry_date, 1, 4) AS INTEGER) AS year, account_code,
  SUM(amount) AS amount, SUM(vat) AS vat, COUNT(*) AS entries
FROM entry GROUP BY ledger_id, year, account_code;
```

계정 24개는 스키마를 만들 때 `Ledger.Types`의 계정표에서 넣습니다.

### 4.6 판 올리기

`PRAGMA user_version`이 스키마의 판입니다. 파일을 열면 모자란 판을 차례로 적용하며, 한 판은 트랜잭션 하나입니다. 이미 나간 판의 문장은 고치지 않고 새 판을 더합니다. 프로그램보다 새 판의 파일이나 간편장부가 아닌 SQLite 파일은 열지 않습니다.

### 4.7 백업

- 수동 백업과 자동 백업 모두 `VACUUM INTO`로 만듭니다. 새 이름으로 다 쓴 뒤에 옛 백업과 바꿉니다.
- 프로그램을 닫을 때 장부 파일 옆 `backup` 폴더에 요일별로 남깁니다. 최근 7일 치가 돌아갑니다.
- 기본 위치는 앱의 자료 폴더에 있는 `ledger.db`입니다. 실행할 때 파일 경로를 넘기면 그 파일을 엽니다.
- 장부를 보호하지 않으면 백업도 암호화하지 않습니다. 개인정보가 들어 있으므로 백업 파일도 조심해서 다뤄야 합니다.

### 4.8 장부 보호

사이드바의 "장부 보호"에서 PIN(숫자 6자리)을 정하면 장부를 열 때마다 묻습니다. 처음에는 꺼져 있습니다. PIN은 한 창에서 하나씩 묻습니다. 여섯 자리가 차면 바로 확인하고, 틀리면 창이 좌우로 흔들립니다(`TPinDialog`). 정할 때는 새 PIN을 묻고 창을 다시 띄워 한 번 더 묻습니다. 둘이 다르면 새 PIN부터 다시 정합니다. 바꾸거나 풀 때는 지금 PIN을 먼저 묻습니다.

- **파일을 암호화합니다.** 화면만 막으면 다른 SQLite 도구로 장부를 읽을 수 있습니다. 플랫폼의 SQLite에 든 SQLite3 Multiple Ciphers의 기본 방식(ChaCha20-Poly1305, PBKDF2-SHA256)을 씁니다. 입력한 글자가 파일의 열쇠이고 따로 저장하지 않습니다.
- **되찾을 방법이 없습니다.** 잊으면 장부를 열 수 없습니다. 정하는 창에서 알립니다.
- **PIN의 한계:** 100만 가지뿐이어서, 파일을 가져간 사람은 앱을 거치지 않고 모두 넣어 볼 수 있습니다. 개발 PC에서 하나를 넣어 보는 데 0.03초가 걸렸으니 코어 하나로도 하루 안에 끝납니다. 같은 PC를 쓰는 사람이 여는 것을 막는 데 알맞습니다. PC나 백업을 잃어버리는 경우까지 막지는 못하므로, 디스크 전체를 암호화하는 BitLocker를 함께 씁니다. 같은 숫자나 이어지는 숫자는 받지 않습니다.
- **다섯 번 틀리면 30초를 기다립니다.** 그 뒤로 틀릴 때마다 두 배씩, 10분까지 늘어납니다. 횟수는 앱의 자료 폴더(`unlock.ini`)에 남아 프로그램을 다시 켜도 이어집니다. 앱에서 넣어 보는 것만 막습니다.
- **바꿀 때는 사본에서 합니다.** 사본을 만들어 암호를 바꾸고 `integrity_check`까지 마친 뒤에 원래 파일과 바꿉니다. 실패하면 원래 파일을 그대로 씁니다.
- **자동 백업 7개도 함께 바꿉니다.** 직접 저장한 백업은 저장할 때의 것으로 열립니다. 엑셀과 인쇄물은 암호화하지 않습니다.
- 열려 있는 동안은 잠그지 않습니다. 자리를 비울 때는 Windows를 잠급니다(Win+L).

## 5. 거래 규칙

### 5.1 부가세

| 과세유형 | 수입, 자산 매도 | 비용, 자산 매입 |
|---|---|---|
| 일반과세자 | 계산서만 0, 나머지는 금액의 10% | 세금계산서, 신용카드, 현금영수증은 10%, 나머지는 0 |
| 간이과세자, 면세사업자 | 0 (금액에 모두 적음) | 0 |

이 값은 처음에 채워 줄 뿐이고 고칠 수 있습니다. 매입세액을 공제받지 않는 카드 결제는 부가세를 0으로 하고 총액을 금액에 적습니다.

합계금액으로 입력하면 공급가액은 `(합계 × 20 + 11) div 22`, 부가세는 나머지입니다. 합계 ÷ 1.1을 원 단위로 반올림한 값이며, 두 값을 더하면 언제나 합계와 같습니다.

### 5.2 저장할 때 거부하는 것

- 거래내용이 없거나 금액이 0원
- 계정과목이 거래 구분과 맞지 않음
- 금액과 부가세의 부호가 다름
- 간이과세자, 면세사업자의 부가세
- 자산과 감가상각비를 간편장부 탭에서 직접 입력
- 마감한 해의 변경

### 5.3 공휴일과 휴무일

| | 공휴일 | 휴무일 |
|---|---|---|
| 정하는 곳 | 법정 공휴일과 대체공휴일은 플랫폼(`System.Holiday`). 임시공휴일과 선거일은 "휴일과 세무일정"에서 더함 | "휴일과 세무일정". 사업장마다 따로 |
| 신고 기한 | 그날이면 다음 업무일로 미룸 | 영향 없음 |
| 달력 | 빨간 글자 | 날짜 아래 "휴무" |

- **정기 휴무:** 요일마다 영업, 매주, 1·3번째, 2·4번째 중에서 고릅니다. "공휴일에 쉼"은 따로 켭니다.
- **따로 정한 날:** 휴가처럼 쉬는 기간이나, 정기 휴무인데 문을 여는 날입니다. 정기 휴무와 공휴일보다 우선합니다. 서로 겹치게 넣을 수는 없습니다.
- 개업 전과 폐업 뒤는 휴무로 치지 않습니다.
- 정기 휴무를 바꾸면 지난달의 표시도 바뀝니다. 이력은 남기지 않으며, 장부의 금액에는 쓰이지 않습니다.

### 5.4 국세청 세무일정

국세청은 한 해의 세무일정을 [공공데이터포털](https://www.data.go.kr/data/15101035/fileData.do)에 CSV로 올립니다. 해마다 1월 중순에 새로 나옵니다. 앱은 인터넷에 직접 연결하지 않습니다. 사용자가 받은 파일을 가져오면 그대로 저장합니다(`tax_day`).

- **열:** 세무내용, 비고, 세무일정(년월일)을 열 이름으로 찾습니다. CP949와 UTF-8을 모두 읽습니다.
- **다시 가져오기:** 새 파일의 첫날부터 마지막 날까지를 새 내용으로 바꾸고, 그 앞뒤는 남깁니다.
- **부가세, 종합소득세, 사업장 현황신고:** 파일이 없어도 계산합니다. 국세청 날짜가 계산한 날짜보다 늦으면 국세청 날짜를 씁니다. 파일이 나온 뒤에 임시공휴일이 생기면 계산한 날짜가 더 늦을 수 있어서, 둘 중 늦은 날입니다.
- **원천세, 지급명세서:** 원천세 신고를 "매달"이나 "반기마다"로 고른 사업장에만, 가져온 기간까지만 나옵니다. 같은 날 내는 지급명세서는 한 줄로 묶습니다. 근로, 일용, 사업, 기타 중 실제로 지급한 것만 내면 됩니다.
- **나오지 않는 것:** 법인세, 교육세, 개별소비세처럼 이 장부와 상관없는 일정, 성실신고확인대상사업자의 일정, 분납, 예정신고와 예정고지입니다. 지방세는 국세청 자료에 없습니다.

### 5.5 반복 거래와 한꺼번에 고치기

임차료처럼 되풀이되는 거래는 `recurring`에 주기(1, 2, 3, 6, 12개월), 날, 시작하는 달과 끝나는 달을 적어 둡니다. 날이 되면 "등록할 거래"에 나오고 현황판도 알려 줍니다. 장부에 저절로 적지는 않습니다. 통신비처럼 금액이 달라지는 것은 고쳐서 등록하고, 없던 달은 건너뜁니다.

- 31일은 말일입니다. 짧은 달에는 그달의 마지막 날로 적습니다.
- 처리한 달은 `recurring_done`에 남습니다. 등록한 거래를 지우면 그달이 다시 나옵니다. 건너뛴 달은 `entry_id`가 비어 있습니다.
- 마감한 연도의 달은 나오지 않습니다. 반복 거래를 지워도 이미 등록한 거래는 남습니다.

여러 거래를 골라 계정, 증빙, 결제, 거래처를 한꺼번에 바꾸거나 지울 수 있습니다. 하나라도 할 수 없으면 모두 그대로 둡니다. 증빙을 바꾸면 낸 돈의 합계는 그대로입니다. 부가세를 나눠 적지 않던 거래에 과세 증빙이 생기면 합계를 금액과 부가세로 나누고, 없어지면 부가세를 금액에 합칩니다.

### 5.6 첨부 파일

사진(jpg, png, gif, bmp, webp, heic, tif)과 PDF를 한 파일에 20MB까지 거래에 붙입니다. 파일은 장부 안의 `attachment`에 들어가므로 PIN 보호와 백업이 함께 적용되고, 그만큼 장부 파일이 커집니다. 거래를 지우면 첨부 파일도 지워집니다. 마감한 연도의 거래에는 더 붙일 수 있지만 지울 수는 없습니다.

사진은 프로그램 안에서 보여 줍니다. PDF와 Windows가 읽지 못하는 사진은 임시 폴더의 `SimpleLedgerFiles`에 풀어 연결된 프로그램으로 열고, 간편장부를 닫을 때 지웁니다. 그 사이에는 암호화하지 않은 사본이 디스크에 있습니다.

### 5.7 세부 계정

고시의 계정 24개는 이름을 바꾸거나 지울 수 없습니다. 신고서식의 줄과 짝이 정해져 있기 때문입니다. 대신 그 아래에 세부 계정을 더합니다. 통신비, 전기·수도요금, 보험료, 교육비는 처음부터 기타비용 아래에 있습니다.

- **쓰는 곳:** 거래 입력, 반복 거래, 여러 거래 수정, 조건, 받은 내역과 분류 규칙, 엑셀 올리기, 계정별 원장입니다. 월별 손익표와 작년 대비에는 상위 계정 아래에 줄이 따로 나오고, 상위 계정의 금액에는 세부 계정이 들어 있습니다. 신고서식에는 상위 계정으로 합산합니다.
- **이름:** 다른 세부 계정이나 기본 계정의 이름(별칭 포함)과 같을 수 없습니다. 엑셀을 올릴 때 이름으로 찾기 때문입니다. 이름을 바꾸면 이미 적은 거래에도 새 이름이 나옵니다.
- **삭제:** 거래가 있으면 지우거나 다른 계정으로 옮길 수 없고 숨길 수만 있습니다. 지우면 그 계정을 쓰던 반복 거래와 규칙은 상위 계정으로 남습니다.
- **숨기기:** 기본 계정도 숨길 수 있습니다. 숨긴 계정은 고르는 목록에서 빠지고, 이미 적은 거래와 집계에는 그대로 나옵니다. 조건과 원장에서는 계속 고를 수 있습니다.
- 감가상각비와 자산 매입·매도 계정에는 세부 계정을 둘 수 없습니다.

### 5.8 자금계획

지금 있는 돈에서 시작해 반복 거래, 외상, 카드대금, 세금, 직접 적은 예정을 날짜순으로 더하고 빼서 돈이 모자라는 날을 찾습니다. 계획은 거래가 아니므로 장부와 신고서식의 숫자를 바꾸지 않습니다. 외상 거래에는 갚은 날과 금액을 여러 번에 나눠 적을 수 있고, 거래처마다 외상을 언제 갚는지 정해 둘 수 있습니다. 카드대금과 세금은 지금은 예정으로 직접 적습니다. 자세한 것은 [cash-plan-design.md](cash-plan-design.md)에 있습니다.

## 6. 감가상각

상각률은 내용연수 2년부터 60년까지의 표이고 1000분율 정수로 둡니다.

```
기준액   = 정액법이면 취득가액, 정률법이면 취득가액 - 전기말 누계액
계산액   = 기준액 × 상각률 × 사용 월수 ÷ 12 (원 미만 반올림, 꼭 0.5원이면 버림)
정률법   : 상각 뒤 잔액이 취득가액의 5% 이하가 되는 해에는 잔액 전부
비망가액 = min(1,000원, 취득가액의 5%)은 언제나 남김
```

- 원 미만은 국세청 작성사례와 같게 처리합니다. 태권도 사례는 4,794,135.86원을 4,794,136원으로 적습니다.
- 취득가액에는 그해까지의 자본적 지출을 더합니다.
- 사용 월수는 취득일(개업일이 더 늦으면 개업일)부터 처분일(폐업일이 더 빠르면 폐업일)까지이고, 한 달이 안 되면 한 달로 봅니다.
- 건물 및 구축물과 무형자산은 정액법만, 토지는 상각하지 않습니다. 차량운반구와 비품의 기본값은 정률법 5년입니다. 기계장치의 내용연수는 업종마다 달라 사용자가 적습니다.
- 한도까지의 금액을 자유롭게 고를 수 있습니다(임의상각). 장부에는 그해 12월 31일 자로 적습니다.
- 뒤 연도의 상각비가 있으면 앞 연도를 고칠 수 없습니다. 상각한 자산의 금액, 방법, 내용연수도 고칠 수 없습니다.
- 자산을 처분한 금액은 수입금액(⑪)에 넣지 않습니다.
- 폐기한 자산은 장부에 남은 장부가액을 △로 적습니다(모텔, 자동차수리, 노래방 작성사례).

## 7. 신고서식 계산

### 7.1 총수입금액 및 필요경비명세서 (부표)

| 줄 | 계산 |
|---|---|
| ⑪ ⑫ | 매출액, 기타수입금액 계정의 합계 |
| ⑬ | ⑪ + ⑫ |
| ⑭ ⑯ | 상품·제품의 기초와 기말 재고 |
| ⑮ | 상품매입 + ㉔ |
| ⑰ | ⑭ + ⑮ - ⑯ |
| ⑱ ⑳ | 원재료의 기초와 기말 재고 |
| ⑲ ㉒ ㉓ | 재료비매입, 제조노무비, 제조경비 |
| ㉑ | ⑱ + ⑲ - ⑳ |
| ㉔ | ㉑ + ㉒ + ㉓ |
| ㉕~㊴ | 급료부터 기타비용까지 각 계정의 합계 |
| ㊵ | ㉕~㊴의 합계 |
| ㊶ | ⑰ + ㊵ |

기초 재고가 없으면 직전연도의 기말 재고를 쓰고, 그것도 없으면 기말과 같게 봅니다. 기말 재고가 없으면 기초와 같게 봅니다.

### 7.2 간편장부소득금액계산서 (제74호)

⑪ = 부표 ⑬, ⑮ = 부표 ㊶, ⑭ = ⑪ - ⑫ + ⑬, ⑱ = ⑮ - ⑯ + ⑰, ⑲ = ⑭ - ⑱, ㉒ = ⑲ + ⑳ - ㉑. ⑫ ⑬ ⑯ ⑰ ⑳ ㉑은 `adjustment`의 종류별 합계입니다.

그해에 영업한 장부를 열로 놓습니다. 임대(30)가 먼저, 사업(40)이 다음입니다. 같은 소득의 장부가 둘 이상이면 그 앞에 합계 열을 둡니다.

### 7.3 대상자 판정

올해 연 사업장뿐이면 대상자입니다. 전문직이면 아닙니다. 나머지는 직전연도 수입금액으로 판정합니다. 수입금액이 가장 큰 장부를 주업종으로 보고 다음 값이 주업종의 기준금액보다 작으면 대상자입니다.

```
환산 수입금액 = Σ (장부의 수입금액 × 주업종 기준금액 ÷ 그 장부의 기준금액)
```

직전연도 수입금액은 직접 적은 값이 우선이고, 없으면 그해 장부에서 계산합니다. 둘 다 없으면 판정하지 않고 "알 수 없음"으로 알립니다.

### 7.3.1 업종코드

"사업장과 장부"의 "찾기"에서 업종을 찾습니다. 코드의 앞자리, 업종 이름, 국세청 설명의 예시(네일아트, 오픈마켓 판매자)로 찾을 수 있습니다. 설명의 "제외"에 적힌 말은 찾지 않습니다. 고르거나 코드 여섯 자리를 적으면 업종 이름과 간편장부 기준이 채워지고, 둘 다 고칠 수 있습니다.

- **자료:** 국세청의 "2025년 귀속 기준(단순)경비율.xlsx"(설명과 분류)와 같은 해의 경비율 고시(업종 이름)입니다. `tools/gen_industries.py`가 두 파일의 코드와 경비율이 모두 같은지 확인하고 합칩니다. 공공데이터포털에 이용허락범위 제한이 없다고 적혀 있습니다.
- **API:** 업종코드나 경비율을 조회하는 국세청 오픈API는 찾지 못했습니다(2026-12-23). 해마다 파일로만 나오며, 앱이 스스로 내려받지 않습니다.
- **간편장부 기준:** 업종이 아니라 직전연도 수입금액의 한도이고 시행령 제208조 제5항 제2호에 세 가지가 있습니다. 표준산업분류의 대분류로 정합니다. 상품중개업과 욕탕업(시행규칙 제95조의2), 주거용 건물 개발 및 공급업은 1억 5천만원, 비주거용 건물 건설업과 그 밖의 부동산 개발 및 공급업은 3억원입니다.

### 7.4 세금 비교

한 해의 종합소득세를 네 가지 신고 방법으로 어림해 나란히 보여 줍니다. 직접 신고할 때 무엇이 가장 적은지, 세무사에게 맡기면 수수료를 얼마까지 낼 만한지 판단하는 데 씁니다(`Ledger.IncomeTax`). 이 파일의 모든 장부를 한 사람의 것으로 보고 더합니다.

| 방법 | 사업소득금액 | 근거 |
|---|---|---|
| 단순경비율 | 수입금액 - 수입금액 × 단순경비율 | 소득세법 시행령 제143조 제3항 1의2 |
| 기준경비율 | 수입금액 - 매입비용, 임차료, 인건비 - 수입금액 × 기준경비율. 단순경비율 소득의 2.8배를 넘으면 2.8배(2027년 귀속까지) | 같은 항 1, 시행규칙 제67조 |
| 간편장부 | 신고서식의 ㉒ | 7.2절 |
| 세무사(복식부기) | 간편장부와 같다고 봄 | |

- **단순경비율 대상:** 올해 연 사업자이거나 직전연도 환산 수입금액이 6천만원, 3,600만원, 2,400만원(업종 묶음 순) 미만이어야 합니다. 인적용역(940으로 시작하는 업종코드)은 3,600만원입니다. 올해 수입금액이 복식부기 기준 이상이어도 안 됩니다.
- **인적용역:** 수입금액 4천만원을 넘는 부분에는 초과율을 씁니다.
- **매입비용, 임차료, 인건비:** 상품과 재료(재고 증감 포함), 임차료, 급료, 제조노무비입니다. 매입과 임차료는 증빙이 "없음"인 거래를 뺍니다. 외주가공비처럼 제조경비에 섞인 매입비용은 가려낼 수 없어 넣지 않습니다. 그래서 기준경비율 소득이 실제보다 크게 나올 수 있습니다.
- **무기장 가산세:** 경비율로 신고하면 산출세액 중 사업소득 몫의 20%입니다. 올해 연 사업자와 직전연도 수입금액 4,800만원 미만은 내지 않습니다(소득세법 제81조의5).
- **기장세액공제:** 간편장부 대상자가 복식부기로 신고할 때만 산출세액 중 사업소득 몫의 20%, 100만원까지입니다(제56조의2).
- **이월결손금:** 장부로 신고할 때만 뺍니다(제45조 제4항).
- **세액공제:** 표준세액공제 7만원만 봅니다. 자녀, 연금계좌 공제와 세액감면은 넣지 않습니다.
- **복식부기 의무자:** 기준경비율의 절반과 3.4배를 씁니다. 무신고가산세는 넣지 않으므로 실제 세금은 더 많습니다.
- **경비율:** 업종코드 1,542개의 2025년 귀속 경비율을 담았습니다(국세청고시 제2026-14호, `Ledger.Industries`). 다른 해에도 이 값을 쓰고 화면에 그렇게 알립니다.

경비율은 장부와 증빙이 없을 때 쓰는 방법입니다(제80조 제3항). 장부의 소득보다 경비율 소득이 적으면 화면에 위험을 알립니다.

다른 소득금액, 소득공제, 이월결손금, 세무사 수수료는 해마다 금액만 받습니다(`tax_plan`). 가족 사항은 묻지 않습니다. 소득공제의 처음 값은 본인 기본공제 150만원입니다.

## 8. 화면

| 탭 | 내용 |
|---|---|
| 현황판 | 첫 화면. 8.1절 |
| 간편장부 | 고시 서식 그대로의 표. 기간(월·분기·반기·연간, 직접 지정)과 검색, 조건(구분, 계정, 증빙, 결제, 거래처, 금액, 첨부 없음). 처음에는 이번 달. 한 해치를 인쇄하려면 연간을 고른다. 새 거래, 수정, 복사, 삭제, 첨부, 반복 거래. 여러 줄을 골라 수정하고 삭제한다 |
| 받은 내역 | 카드 문자와 은행 거래내역. 확정하거나 제외하기를 기다리는 것, 확정한 것, 제외한 것. [import-design.md](import-design.md) 8절 |
| 자금계획 | 지금 있는 돈, 앞으로의 잔액, 돈이 들고 나는 날의 표. 장부와 연도를 고르는 것과 상관없이 파일 전체를 본다. [cash-plan-design.md](cash-plan-design.md) 5절 |
| 자산대장 | 자산과 그해 상각. 새 자산, 수정, 삭제, 자본적 지출, 처분, 감가상각비, 모두 한도액까지 상각 |
| 거래처 | 추가, 수정, 삭제. 외상을 언제 갚는지 |
| 현황과 집계 | 집계표(유형별, 부가가치세, 증빙 없는 거래, 월별 손익, 작년 대비, 거래처별), 거래처별 원장, 계정별 원장, 거래 구분별 현황 4종, 외상 잔액. 원장과 현황은 간편장부와 같은 기간을 보여 준다. 숫자를 두 번 누르면 그 거래들이 나온다 |
| 신고서식 | 서식 5종 |
| 세금 비교 | 단순경비율, 기준경비율, 간편장부, 세무사의 세금(7.4절) |
| 신고 전 점검 | 점검 결과. 두 번 누르면 그 거래로 감 |

위쪽에서 장부와 귀속연도를 고르면 모든 탭이 따라 바뀝니다. 인쇄와 엑셀 저장은 지금 보이는 표를 대상으로 합니다. 신고서식 5종을 한 번에 엑셀로 저장하는 단추는 신고서식 탭에 있습니다. 사이드바에서 그해를 마감하면 연도 옆에 "마감됨"이 보이고 그해를 고치는 단추가 모두 꺼집니다.

왼쪽 사이드바가 메뉴입니다. 장부, 집계와 신고, 설정으로 묶고, 아래쪽에 장부 관리, 장부 열기, 백업, 장부 보호를 둡니다. ☰ 단추를 누르면 아이콘만 남습니다. 받은 내역과 반복 거래에는 기다리는 건수가 나옵니다. 이름 끝에 "..."이 있는 것은 창을 엽니다.

탭은 사이드바에서 고를 때 열리고 × 단추로 닫습니다. 현황판만 늘 열려 있습니다. 닫은 탭을 다시 열면 고른 기간과 조건이 그대로입니다. 끝낼 때 열려 있던 탭과 사이드바의 상태는 다음에도 남고, 시작 화면은 현황판입니다. 처음 쓸 때는 현황판과 간편장부만 열려 있습니다.

맨 윗줄에는 장부, 귀속연도, 인쇄, 엑셀로 저장만 둡니다. 엑셀 올리기와 그 양식은 간편장부 탭의 "더 보기"와 거래처 탭의 "엑셀 업로드"에 있습니다.

용지의 가로·세로 방향은 표마다 정해져 있습니다(`TSheet.Landscape`). 인쇄는 표의 폭을 종이에 맞춰 줄입니다. 56%까지 줄여도 한 장에 들어가지 않으면 62% 이상의 크기로 열을 여러 장에 고르게 나누고, 첫 열을 장마다 다시 넣습니다.

"장부 묶음 출력"은 고른 장부와 표를 차례로 이어 한 번에 인쇄하거나 PDF, 엑셀로 저장합니다. 표지(제목, 상호, 기간, 차례), 결재란, 쪽 번호(이어서, 장부마다, 없음), 용지 방향을 고르며, 고른 것은 다음에도 남습니다. 결재란은 표지에, 표지가 없으면 첫 장에 들어갑니다. 내용이 없는 표는 빼고 묶습니다. PDF는 Windows의 "Microsoft Print to PDF" 프린터로 만듭니다.

### 8.1 현황판

장부를 열면 맨 먼저 나오는 탭입니다. 얼마 벌었나, 어디에 썼나, 세금은 얼마쯤인가, 지금 무엇을 해야 하나에 답합니다. 고른 장부 하나와 귀속연도 하나를 보여 줍니다.

```
┌ 수입금액 ┐┌ 필요경비 ┐┌ 소득금액 ┐┌ 부가가치세 ┐┌ 내년 기준 ┐
│ 숫자     ││          ││          ││            ││           │
└ 작년 대비┘└ 수입의 % ┘└──────────┘└ 매출-매입  ┘└ 금액/기준 ┘
┌ 월별 수입과 비용 ┐┌ 비용이 큰 계정과목 ┐┌ 오늘 날짜  오늘 ┐
│ 세로 막대, 12달  ││ 가로 막대, 큰 것부터││ 달력, 고른 날   │
└──────────────────┘└────────────────────┘└─────────────────┘
┌ 확인할 것 n건 ─────────────────────┐┌ 다가오는 신고 ────────────┐
│ 구분 │ 내용                        ││ 기한 │ 남은 날 │ 신고     │
└────────────────────────────────────┘└───────────────────────────┘
```

| 항목 | 계산 | 까닭 |
|---|---|---|
| 수입금액, 필요경비, 소득금액 | 제74호서식의 ⑭, ⑱, ㉒ | 신고서식과 언제나 같은 숫자 |
| 작년 대비 | 장부의 수입 합계. 올해면 오늘까지와 작년 같은 날까지, 지난해면 한 해 전체 | 진행 중인 해를 작년 전체와 견주면 늘 줄어든 것처럼 보입니다. 작년 거래가 없으면 비워 둡니다. |
| 부가가치세 | 이번 과세기간(6개월)의 매출세액 - 매입세액. 음수면 "환급 예상" | 일반과세자만. 장부만으로 셈한 어림값이라 예정고지세액, 공제받지 못하는 매입세액, 세액공제는 들어 있지 않습니다. |
| 내년 간편장부 기준 | 올해 환산 수입금액 ÷ 기준금액 (7.3절) | 100% 이상이면 내년부터 복식부기 의무자이므로 미리 알아야 합니다. 이때 붉은색으로 표시하고 "복식부기"라고 적습니다. |
| 월별 수입과 비용 | 장부에 적은 금액. 감가상각비 제외 | 감가상각비는 12월 31일 한 줄이라 12월만 튀어 보입니다. |
| 비용이 큰 계정과목 | 큰 것부터 6개, 나머지는 "그 밖" | 감가상각비를 포함한 비용 전체 |
| 달력 | 거래가 있는 날은 파란 점, 신고 기한은 빨간 점. 고른 날의 거래 건수, 수입과 비용(부가세와 감가상각비 제외), 신고 기한 | 날을 두 번 누르면 간편장부의 그날로 갑니다. 일요일과 공휴일은 빨간 글자이고, 휴무일에는 "휴무"라고 적습니다. 날짜 아래에는 음력을 보이며, "휴일과 세무일정"의 "달력에 음력 표시"로 끕니다. 휴무일의 음력은 날을 고르면 나옵니다. 자정이 지나면 오늘 날짜가 바뀝니다. |
| 확인할 것 | 9절의 오류와 확인. 안내는 뺌 | 두 번 누르면 그 거래로, 거래가 없으면 신고 전 점검 탭으로 갑니다. |
| 다가오는 신고 | 오늘부터 1년 안의 기한을 가까운 것부터 | 귀속연도와 상관없이 오늘 날짜로 셈합니다. |

- **신고 기한:** 일반과세자는 1월 25일과 7월 25일, 간이과세자는 1월 25일, 면세사업자는 사업장 현황신고 2월 10일입니다. 종합소득세는 모두 5월 31일입니다. 토요일, 일요일, 공휴일이면 다음 업무일로 미룹니다(5.3절). 국세청 파일을 가져오면 원천세와 지급명세서도 나옵니다(5.4절). 예정고지 납부, 간이과세자의 예정신고, 폐업 신고 기한은 나오지 않습니다.
- **색:** 수입은 파랑, 비용은 주황이고 두 차트에서 같습니다. 어두운 화면에는 밝기를 따로 맞춘 색을 씁니다. 증감은 색이 아니라 ▲▼로 나타냅니다.
- **차트의 숫자:** 만원 단위로 반올림합니다. 월별 차트는 막대에 마우스를 올리면 값이 보이고, 비용 막대에는 금액을 적어 둡니다. 인쇄와 엑셀 저장은 원 단위의 월별 표를 내보냅니다.
- **저장하지 않음:** 숫자는 저장하지 않습니다. 탭을 열 때마다 장부에서 다시 계산합니다.
- **자금 알림:** 자금계획을 시작했고 30일 안에 돈이 모자라거나 남겨 둘 금액보다 적은 날이 있으면 "확인할 것"의 맨 위에 적습니다. 두 번 누르면 자금계획으로 갑니다.
- **넣지 않은 것:** 종합소득세 예상액은 사업소득 밖의 자료가 필요합니다.

### 8.2 배치 규칙

단위는 96 DPI의 픽셀입니다.

- **주 창:** 명령, 장부 선택, 탭은 회색 영역 하나이고 그 아래가 본문입니다. 본문의 양옆 여백은 16, 위는 12입니다. 단추 줄, 표, 카드가 모두 이 선에서 시작합니다.
- **표:** 마지막 열이 글이면 남는 폭을 채우고, 금액이면 제 폭을 지킵니다.
- **현황판:** 폭을 다섯 칸으로 나누고 사이를 12 띄웁니다. 숫자 칸은 한 칸, 왼쪽 카드는 세 칸, 오른쪽 카드는 두 칸을 차지합니다. 숫자 칸은 제목을 왼쪽 위에, 금액과 설명을 오른쪽 끝에 맞추고, 제목과 설명은 보조색입니다. 창이 커지면 차트가 늘어나고 목록의 높이는 200으로 같습니다.
- **대화상자:** 폭은 560(거래처만 400), 여백은 20, 줄 간격은 32입니다. 이름표 92와 입력란 156을 한 쌍으로 두 단을 놓고, 긴 입력란은 끝까지 씁니다. 높이는 줄 수에서 정해집니다.
- **구역:** 관련된 입력란은 굵은 제목 아래에 묶습니다.
- **단추:** 확인과 취소는 오른쪽 아래, 목록의 추가와 편집(삭제)은 목록의 오른쪽 위에 둡니다. 두 쌍의 세로선이 같습니다.

날짜는 모두 달력을 펼쳐 고르고, 숫자로 칠 수도 있습니다. 공휴일은 빨간 글자입니다. 비워도 되는 날짜(폐업일, 유형 적용일, 기간의 끝)는 Delete 키로 지웁니다. 반복 거래의 시작하는 달과 끝나는 달도 달력에서 고르며, 고른 날의 달만 씁니다.

## 9. 신고 전 점검

| 코드 | 단계 | 조건 |
|---|---|---|
| `eligibility` | 오류 | 복식부기 의무자로 판정됨 |
| `eligibility-unknown` | 확인 | 직전연도 수입금액을 모름 |
| `industry-code` | 확인 | 주업종코드가 없음 |
| `outside-business` | 확인 | 개업 전이나 폐업 뒤의 거래 |
| `entertainment-evidence` | 오류 | 기업업무추진비가 3만원을 넘는데 법정 증빙이 없음 |
| `evidence` | 확인 | 그 밖의 비용과 자산이 3만원을 넘는데 법정 증빙이 없음 |
| `inbox` | 확인 | 그해의 받은 내역 중 확정도 제외도 하지 않은 것이 있음 |
| `daily-total` | 안내 | 하루 합계로 적은 매출이 50건 미만 |
| `partner` | 안내 | 비용이나 자산 매입에 거래처가 없음 |
| `inventory` | 확인 | 매입은 있는데 기말 재고가 없음 |
| `inventory-carry` | 오류 | 기초 재고가 직전연도 기말과 다름 |
| `depreciation` | 안내 | 상각할 수 있는데 적지 않음 |
| `small-asset` | 안내 | 그해에 산 100만원 이하 자산 |
| `attach-depreciation`, `attach-donation` | 안내 | 함께 낼 서류 |
| `entertainment-limit` | 확인 | 기업업무추진비가 기본 한도(중소기업 3,600만원, 그 밖 1,200만원, 월할)를 넘음 |
| `loss` | 안내 | 결손금 |
| `keep` | 안내 | 보존 기한(귀속연도 + 6년의 5월 31일) |

금액 3만원은 부가세를 더한 값입니다. 급료, 제세공과금, 지급이자, 기부금, 제조노무비처럼 법정 증빙 대상이 아닌 계정은 `evidence`에서 뺍니다. 거래내용에 "보험료"가 있는 거래도 뺍니다.

## 10. 엑셀

### 거래 올리기

첫 20줄 안에서 `날짜`로 시작하는 제목을 찾아 열을 맞춥니다. 필요한 열은 `날짜, 계정과목_대, 계정과목_소, 거래내용, 금액, 비고`이고 `거래처, 부가세, 결제, 메모`는 없어도 됩니다. `계정과목_대`는 수입 또는 비용, `비고`는 증빙 이름이나 약자(세계, 계, 카드, 현영, 영)입니다. 제목과 계정 이름을 국세청 프로그램의 양식에 맞췄으므로, 그 양식도 `.xlsx`로 저장하면 같은 열로 읽습니다.

- 부가세 칸이 비면 5.1절의 규칙으로 채우고, 0이라고 적으면 0으로 둡니다.
- 줄마다 `처리결과` 열에 `등록 OK`, `입력실패 : 사유`, `중복: 이미 장부에 있음`을 적습니다.
- 일자, 계정, 거래처, 금액, 거래내용이 모두 같은 거래는 건너뜁니다. 하루에 똑같은 거래가 두 번 있었다면 거래내용을 다르게 적어야 합니다.
- `등록 OK`인 줄은 다시 읽지 않으므로, 실패한 줄만 고쳐 같은 파일을 다시 올리면 됩니다.

### 내려받기

보이는 표를 `.xlsx`로 저장합니다. 금액은 숫자 칸입니다. "신고서식 모두 엑셀로"는 두 서식과 장부별 감가상각비 명세서를 시트로 나눠 한 파일에 담습니다.

## 11. 시험

```powershell
# lumi 폴더에서
.\bin\lumi.exe build ..\samples\simpleledger\tests
$env:PATH = "$PWD\bin;$env:PATH"      # lumisqlite.dll
..\samples\simpleledger\out\tests\EngineTest.exe
```

국세청이 인쇄한 숫자를 기준값으로 씁니다.

| 시험 | 자료 | 기준값 |
|---|---|---|
| TestManual | 프로그램 3.6 설명서의 예 | 상각비 2,255,000과 1,237,995, ⑲ 8,492,005 |
| TestWholesaler | 작성사례: 의류 도매(513121) | ⑰ 113,600,000, ㊶ 169,458,500, ㉒ 68,111,500 |
| TestMaker | 작성사례: 스크린 인쇄(222102) | ㉔ 46,400,000, ㊶ 81,643,000, ㉒ 55,607,000 |
| TestCaseBooks | 작성사례 13개 업종 전부(`tests/CaseBooks.pas`) | 부표 ⑪~㊶과 소득금액계산서 ⑪~㉒의 모든 줄, 감가상각비, 폐기 자산 |
| TestCarriedAssets | 2년 전에 산 자산 4건 | 올해 1월 1일 장부가액과 올해 상각비 |

나머지 시험:

- **TestDepreciation**: 두 방법, 내용연수 59종, 금액 6종, 첫해 월수 2종을 끝까지 상각해 비망가액이 남는지 확인
- **TestRules**: 거부해야 하는 변경, 마감, 되돌리기, 백업
- **TestProtection**: 암호화한 파일과 백업에 글자가 남지 않는지, 틀린 PIN, 쓰는 중인 파일, 풀기, PIN의 조건
- **TestDashboard**: 현황판의 숫자가 신고서식과 같은지, 작년 같은 기간 비교, 부가세, 비용 순위, 신고 기한과 주말
- **TestSheets**: 거래 3,000건에서 장부, 집계표, 서식의 합계가 같은지 확인
- **CashTests**: 자금계획의 계산 예(엑셀까지), 같은 돈을 한 번만 세기, 외상을 나눠 갚기
- **TestImport**: 올리기 결과와 두 번 올리기
- **TestMessages**, **TestStatements**, **TestInbox**, **TestCancellations**, **TestAccounts**, **TestOldFile**, **TestMarkup**, **TestCardLists**, **TestLayouts**, **TestMatching**, **TestMatchedCancellations**, **TestBankMatching**, **TestAbroad**, **TestRules**, **TestPeriods**, **TestMany**: 받은 내역과 1판 파일 올리기([import-design.md](import-design.md) 12절)
- **TestSubAccounts**: 세부 계정의 이름과 삭제 규칙, 숨기기, 상위 계정으로 합산되는 신고서식
- **TestVouchers**, **TestAttachments**, **TestBooks**: 한꺼번에 고치기와 반복 거래, 첨부 파일, 원장과 집계표
- **TestPlain**, **TestChecks**: 금액·날짜·사업자번호, 점검과 대상자 판정

### 11.1 연습용 장부

작성사례 13개를 장부 파일로 만들어 앱에서 열어 볼 수 있습니다. 파일은 `out/practice`에 생기고, 이미 있는 파일은 덮어쓰지 않습니다.

```powershell
# lumi 폴더에서, PATH 는 위와 같게
.\bin\lumi.exe build ..\samples\simpleledger\practice
..\samples\simpleledger\out\tests\PracticeBooks.exe
```

- 연도는 2026년입니다. 사례에 적힌 1월 거래가 그대로 있고, 사례가 생략한 거래는 계정과목마다 합계 한 줄로 12월 31일에 넣었습니다. 그래서 신고서식이 사례와 같게 나옵니다.
- 개업일, 직전연도 수입금액, 사업자등록번호는 사례에 없거나 가려져 있습니다. 개업일은 2015년 1월 1일로 두었습니다.
- 생략된 거래의 증빙은 알 수 없어 비워 두었으므로, 신고 전 점검에 증빙을 확인하라는 항목이 나옵니다.
- 한식 사례의 재료비는 서식에서 ⑮ 당기 상품매입액에 바로 들어갑니다. 앱에서도 음식점의 재료비는 상품매입으로 적습니다.
- 사례끼리 숫자가 맞지 않는 곳은 `CaseBooks.pas` 머리말에 적었습니다.
- 국세청 안내 페이지에는 작성사례를 다시 배포해도 되는지 적혀 있지 않습니다. 연습용 장부는 배포판과 설치 파일에 넣지 않습니다.

## 12. 실행

```powershell
# lumi 폴더에서
.\bin\lumi.exe run ..\samples\simpleledger
```

`bin\SimpleLedger.exe`를 직접 실행하면 SQLite 엔진(`lumisqlite.dll`)을 찾지 못한다는 안내가 나오고 끝납니다. `lumi run`은 이 DLL이 있는 `lumi\bin`을 PATH에 넣고 실행합니다. 두 번 눌러 실행하거나 다른 PC로 옮기려면 배포판을 만듭니다. `out\dist`에 필요한 DLL이 함께 들어가고, `out\installer`에 설치 파일이 나옵니다.

```powershell
.\bin\lumi.exe package ..\samples\simpleledger
```

장부가 없는 파일로 시작하면 메인 창보다 먼저 "간편장부 시작" 위저드(`FirstRunForm`)가 열립니다. 사업장, 과세유형, 업종, 장부 보호, 확인의 다섯 단계이고, 상호와 개업일만 적어도 끝낼 수 있습니다. 완료를 누르면 메인 창이 열리고, 취소하면 프로그램이 끝납니다. 다음에 실행하면 위저드가 다시 열립니다.

## 13. 법이 바뀌면 고칠 곳

| 바뀌는 것 | 고칠 곳 |
|---|---|
| 계정과목, 서식의 줄 번호 | `Ledger.Types`의 `AccountTable`, `Ledger.Reports`. 계정이 늘면 스키마도 새 판 |
| 대상자 기준금액 | `Ledger.Types`의 `ScaleLimits` |
| 상각률, 비망가액 | `Ledger.Depreciation` |
| 증빙 기준, 기업업무추진비 한도, 보존 기간 | `Ledger.Checks`, `Ledger.Reports`의 `ReceiptSheet` |
| 신고 기한 | `Ledger.Dashboard`의 `DeadlinesOf` |
| 부가세율 | `UsualVat`, `SplitGross` |
| 경비율과 업종코드(해마다 봄) | 국세청 누리집의 엑셀과 고시로 `tools/gen_industries.py` 실행(7.3.1절), `Ledger.Industries`의 `RatesYear` |
| 소득세율, 공제, 가산세, 배율 | `Ledger.IncomeTax` |

지금은 기준값이 연도별로 나뉘어 있지 않습니다. 기준이 바뀌는 해가 오면 연도를 받는 함수로 바꿔야 합니다. 간편장부 고시의 재검토기한은 2027년 7월 18일입니다.

## 14. 책임의 한계

이 프로그램은 장부 작성과 서식 계산을 돕습니다. 세무 자문이 아니며 국세청이 검증한 프로그램도 아닙니다. 신고하기 전에 그해의 법령과 서식을 확인하고, 애매한 세무조정은 세무대리인이나 국세상담센터(126)에 물어야 합니다.

## 15. 출처

- [2025년 귀속 기준(단순)경비율과 업종코드 설명, 국세청](https://www.nts.go.kr/nts/na/ntt/selectNttInfo.do?bbsId=1143&nttSn=1350751&mi=2207)
- [2025년 귀속 경비율 고시, 국세청고시 제2026-14호(2026. 3. 30.)](https://www.law.go.kr/LSW/flDownload.do?flSeq=162974109)
- [소득세법(시행 2026. 7. 1.)](https://www.law.go.kr/법령/소득세법), [소득세법 시행규칙](https://www.law.go.kr/법령/소득세법시행규칙)
- [국세청 간편장부 안내, 작성 프로그램 3.6, 업종별 작성사례](https://www.nts.go.kr/nts/cm/cntnts/cntntsView.do?cntntsId=7670&mi=2231)
- [간편장부 고시, 국세청고시 제2024-19호(2024. 7. 19.)](https://law.go.kr/LSW/admRulLsInfoP.do?admRulSeq=2100000244330)와 [별표](https://www.law.go.kr/LSW/flDownload.do?flSeq=142505083)
- [소득세법 시행규칙 별지 제74호서식과 부표](https://www.law.go.kr/LSW/flDownload.do?flSeq=151084497)
- [소득세법 시행령(시행 2026. 12. 3.)](https://www.law.go.kr/LSW/lsInfoR.do?lsiSeq=292131&efYd=20261203)
