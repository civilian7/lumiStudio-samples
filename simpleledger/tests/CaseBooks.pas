unit CaseBooks;

{ The thirteen case books of the National Tax Service, one a line of business, as data: what January has, line by line,
  and the finished return. The sums the case books leave out ("the rest omitted") are one entry an account on the last
  day of the year, so the year adds up to the printed return. The year is written 202x there and is 2026 here.

  Where a case book disagrees with itself:
  - 02 interior: advertising of January (150,000) is not in the sums of the year; taken out again at the end.
  - 03 machine: the total under the book is 81,295,900, the accounts and the return have 81,350,020; the return is right.
  - 05 grocery and 07 restaurant: the text has a tax invoice for the telephone, the table no mark; 05 has it under taxes
    in the table and under other expenses in the text. The text is used.
  - 09 lease: the tax of the lamps is printed as 40,000 in the table and 4,000 in the text; 4,000 is used.
    Line 14 of its return is empty; the text gives 70,850,000.
  - 10 taekwondo: supplies of January (22,000) are not in the sums of the year; taken out again at the end.
  - 11 and 12, simple taxpayers: the table splits the tax off, the notes and the return do not; it is in the amount. }

interface

{$REGION 'uses'}
uses
  Ledger.Types,
  Ledger.Store;
{$ENDREGION}

const
  CaseYear = 2026;

type
  { the tables are lines of fields with a bar between them }
  TCaseBook = record
    FileName: string;
    TradeName: string;
    Industry: string;
    IndustryCode: string;
    { goods at the start and the end of the year; '' not counted }
    Stock: string;
    Address: string;
    VatType: TVatType;
    IncomeType: Integer;
    ScaleGroup: TScaleGroup;
    { day, account, description, partner, amount, tax, evidence, payment, remark }
    Entries: string;
    { name, kind, day, cost, tax, partner, method, written off before the year, scrapped on, written off in the year }
    Assets: string;
    { kind, reason, amount }
    Adjustments: string;
    { the printed lines that are not zero: number=amount }
    Expenses: string;
    Income: string;
  end;

function CaseCount: Integer;
function CaseBookOf(AIndex: Integer): TCaseBook;
{ writes the book into an empty store; the result is the ledger }
function WriteCaseBook(AStore: TLedgerStore; const ACase: TCaseBook): Int64;
{ the printed amount of a line, zero when it is not there }
function PrintedLine(const ALines: string; ANumber: Integer): Int64;
function LinesOf(const AText: string): TArray<string>;

implementation

{$REGION 'uses'}
uses
  System.SysUtils;
{$ENDREGION}

const
  Cases: array[0..12] of TCaseBook = (
    (FileName: '01-screen-printing'; TradeName: '한국인쇄'; Industry: '제조/스크린인쇄'; IndustryCode: '222102'; Stock: '';
      Address: '서울 영등포 문래'; VatType: vtGeneral; IncomeType: 40; ScaleGroup: sgIndustry;
      Entries: '''
        2026-01-03|sales|카달로그 3,000권|㈜동서상사|17000000|1700000|TaxInvoice|Cash|
        2026-01-07|sales|명함제작 200박스|㈜남해상사|1000000|100000|TaxInvoice|Credit|
        2026-01-09|material|미색지 30롤|㈜소망제지|4000000|400000|TaxInvoice|Cash|
        2026-01-10|entertainment|㈜송무기획 접대|다성회관|200000|0|None|Cash|
        2026-01-10|mfg_expense|카달로그 인쇄외주|한라인쇄|800000|80000|TaxInvoice|Cash|
        2026-01-14|tax|주차위반 과태료|영등포구청|50000|0|None|Cash|
        2026-01-25|salary|사무직 급여|이나나|2000000|0|None|Cash|
        2026-01-25|mfg_labor|노무직 급여|홍길동|2000000|0|None|Cash|
        2026-01-25|welfare|직원 건강보험료|건강보험공단|150000|0|None|Cash|
        2026-01-26|vehicle|유류비|행복주유소|60000|6000|Card|Card|
        2026-01-28|mfg_expense|공장 1월 전기요금|한국전력|200000|20000|TaxInvoice|Cash|
        2026-01-30|other_expense|휴대전화요금|서울텔레콤|100000|10000|TaxInvoice|Cash|
        2026-12-31|sales|생략된 거래||119000000|11900000|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|material|생략된 거래||11500000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|mfg_labor|생략된 거래||22000000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|mfg_expense|생략된 거래||5900000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|salary|생략된 거래||22000000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|tax|생략된 거래||900000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|entertainment|생략된 거래||3000000|0|Card|Card|국세청 사례에서 생략된 거래의 합계
        2026-12-31|vehicle|생략된 거래||1200000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|welfare|생략된 거래||2600000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|other_expense|생략된 거래||1630000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        ''';
      Assets: '''
        스크린인쇄기|Fixture|2026-01-20|3000000|300000|㈜대한무역|DecliningBalance|0||1353000
        ''';
      Adjustments: '''
        ExpenseExclude|증빙 없는 기업업무추진비|200000
        ExpenseExclude|주차위반 과태료|50000
        ''';
      Expenses:
        '11=137000000 13=137000000 15=46400000 17=46400000 19=15500000 21=15500000 22=24000000 23=6900000 ' +
        '24=46400000 25=24000000 26=950000 29=3200000 31=1353000 32=1260000 35=2750000 39=1730000 ' +
        '40=35243000 41=81643000';
      Income: '11=137000000 14=137000000 15=81643000 16=250000 18=81393000 19=55607000 22=55607000'),
    (FileName: '02-interior'; TradeName: '한국인테리어'; Industry: '건설/인테리어'; IndustryCode: '452106'; Stock: '';
      Address: '서울 강서 염창'; VatType: vtGeneral; IncomeType: 40; ScaleGroup: sgIndustry;
      Entries: '''
        2026-01-05|sales|인테리어수입|정하늘|5000000|500000|TaxInvoice|Cash|
        2026-01-06|mfg_expense|철거비|한일철거|1500000|150000|TaxInvoice|Cash|
        2026-01-07|material|인테리어자재|강서목재|2000000|200000|TaxInvoice|Cash|
        2026-01-08|material|인테리어자재|고려타일|2500000|250000|TaxInvoice|Cash|
        2026-01-10|sales|인테리어수입|신윤복|3000000|300000|CashReceipt|Cash|
        2026-01-11|mfg_expense|전기공사|김홍도|200000|0|None|Cash|사업소득 지급명세서
        2026-01-13|entertainment|고려타일 접대|한성면옥|200000|0|None|Cash|
        2026-01-14|mfg_expense|도배용역|윤선도|300000|0|None|Cash|사업소득 지급명세서
        2026-01-16|advertising|인터넷광고|한신광고|150000|15000|TaxInvoice|Cash|
        2026-01-18|rent|1월 임차료|홍길동|1300000|130000|TaxInvoice|Cash|
        2026-01-20|sales|인테리어수입|정하늘|20000000|2000000|TaxInvoice|Cash|
        2026-01-20|salary|직원 급여|강나나|1500000|0|None|Cash|
        2026-01-20|welfare|직원 건강보험료|건강보험공단|50000|0|None|Cash|
        2026-01-23|tax|주차위반과태료|종로구청|60000|0|None|Cash|
        2026-01-25|tax|1월 전기요금|한국전력|42000|4200|TaxInvoice|Cash|
        2026-01-25|vehicle|유류대|대일 주유소|80000|8000|Card|Card|
        2026-12-31|sales|생략된 거래||106000000|10600000|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|material|생략된 거래||44230000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|mfg_expense|생략된 거래||24400000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|salary|생략된 거래||16500000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|tax|생략된 거래||1411900|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|rent|생략된 거래||14300000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|entertainment|생략된 거래||1170000|0|Card|Card|국세청 사례에서 생략된 거래의 합계
        2026-12-31|vehicle|생략된 거래||1247000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|welfare|생략된 거래||780000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|advertising|생략된 거래||-150000|0|None|Cash|국세청 사례의 연간 합계에 없는 금액
        ''';
      Assets: '''
        설계프로그램|Intangible|2024-01-06|20000000|0||StraightLine|8000000||4000000
        ''';
      Adjustments: '''
        ExpenseExclude|증빙 없는 기업업무추진비|200000
        ExpenseExclude|주차위반 과태료|60000
        ''';
      Expenses:
        '11=134000000 13=134000000 15=75130000 17=75130000 19=48730000 21=48730000 23=26400000 24=75130000 ' +
        '25=18000000 26=1513900 27=15600000 29=1370000 31=4000000 32=1327000 35=830000 40=42640900 ' +
        '41=117770900';
      Income: '11=134000000 14=134000000 15=117770900 16=260000 18=117510900 19=16489100 22=16489100'),
    (FileName: '03-construction-machine'; TradeName: '한국중기'; Industry: '건설/건설장비 운영'; IndustryCode: '453000'; Stock: '';
      Address: '서울 강서 화곡'; VatType: vtGeneral; IncomeType: 40; ScaleGroup: sgIndustry;
      Entries: '''
        2026-01-03|sales|○○공사|㈜남북건설|8000000|800000|TaxInvoice|Cash|
        2026-01-07|entertainment|㈜남북 접대|서해식당|200000|0|None|Cash|
        2026-01-09|vehicle|유류비|한국주유소|730000|73000|TaxInvoice|Cash|
        2026-01-10|salary|직원 급여|김성택|2500000|0|None|Cash|
        2026-01-10|welfare|직원 건강보험료|건강보험공단|90000|0|None|Cash|
        2026-01-12|sales|○○공사|㈜동산건설|5000000|500000|TaxInvoice|Cash|
        2026-01-20|vehicle|건설기계수리(01나****)|우리정비소|300000|30000|TaxInvoice|Cash|
        2026-01-25|vehicle|유류비|아시아주유소|450000|45000|Card|Card|
        2026-01-28|tax|주차위반과태료|양천구청|100000|0|None|Cash|
        2026-01-30|other_expense|휴대전화요금|서울텔레콤|150000|15000|TaxInvoice|Cash|
        2026-12-31|sales|생략된 거래||104000000|10400000|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|salary|생략된 거래||29500000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|tax|생략된 거래||1300000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|entertainment|생략된 거래||600000|0|Card|Card|국세청 사례에서 생략된 거래의 합계
        2026-12-31|vehicle|생략된 거래||29460000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|welfare|생략된 거래||480000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|other_expense|생략된 거래||1500000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        ''';
      Assets: '''
        굴삭기(02고****)|Vehicle|2026-01-14|31020000|3000000|㈜최신중공업|DecliningBalance|0||13990020
        ''';
      Adjustments: '''
        ExpenseExclude|증빙 없는 기업업무추진비|200000
        ExpenseExclude|주차위반 과태료|100000
        ''';
      Expenses:
        '11=117000000 13=117000000 25=32000000 26=1400000 29=800000 31=13990020 32=30940000 35=570000 ' +
        '39=1650000 40=81350020 41=81350020';
      Income: '11=117000000 14=117000000 15=81350020 16=300000 18=81050020 19=35949980 22=35949980'),
    (FileName: '04-clothing-wholesale'; TradeName: '한국의류'; Industry: '도소매/의류도매'; IndustryCode: '513121'; Stock: '13500000|27300000';
      Address: '서울 중 남대문로'; VatType: vtGeneral; IncomeType: 40; ScaleGroup: sgTrade;
      Entries: '''
        2026-01-05|goods|의류매입|㈜다성의류|5000000|500000|TaxInvoice|Cash|
        2026-01-05|supplies|비닐매입|형제비닐|70000|7000|TaxInvoice|Cash|
        2026-01-06|supplies|마네킹구입|㈜한성|100000|10000|TaxInvoice|Cash|
        2026-01-06|sales|의류매출|나라패션|4000000|400000|TaxInvoice|Cash|
        2026-01-07|vehicle|자동차보험료|㈜한성화재|400000|0|None|Cash|
        2026-01-09|sales|의류매출|해성의류|5000000|500000|TaxInvoice|Cash|
        2026-01-10|vehicle|유류비|미성주유소|80000|8000|Card|Card|
        2026-01-10|rent|1월 임차료|홍길동|1500000|150000|TaxInvoice|Cash|
        2026-01-13|sales|의류매출|서진의류|6000000|600000|TaxInvoice|Cash|
        2026-01-20|salary|직원 급여|강진이|1500000|0|None|Cash|
        2026-01-20|welfare|직원 건강보험료|건강보험공단|50000|0|None|Cash|
        2026-01-21|tax|주차위반 과태료|중구청|40000|0|None|Cash|
        2026-01-21|other_income|일자리안정자금|근로복지공단|30000|0|None|Cash|
        2026-01-25|tax|1월 전기요금|한국전력|37000|3700|TaxInvoice|Cash|
        2026-01-26|goods|의류매입|㈜세명패션|4000000|400000|TaxInvoice|Cash|
        2026-01-27|entertainment|거래처 경조사|㈜다성의류|100000|0|None|Cash|
        2026-12-31|sales|생략된 거래||222170000|19250000|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|other_income|생략된 거래||330000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|goods|생략된 거래||118400000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|salary|생략된 거래||16500000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|tax|생략된 거래||1075000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|rent|생략된 거래||16500000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|entertainment|생략된 거래||720000|0|Card|Card|국세청 사례에서 생략된 거래의 합계
        2026-12-31|vehicle|생략된 거래||1890000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|supplies|생략된 거래||250000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|welfare|생략된 거래||840000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        ''';
      Assets: '''
        승합차(56너1234)|Vehicle|2026-01-06|31500000|3000000|㈜한일자동차|DecliningBalance|0||14206500
        ''';
      Adjustments: '''
        ExpenseExclude|주차위반 과태료|40000
        ''';
      Expenses:
        '11=237170000 12=360000 13=237530000 14=13500000 15=127400000 16=27300000 17=113600000 25=18000000 ' +
        '26=1152000 27=18000000 29=820000 31=14206500 32=2370000 34=420000 35=890000 40=55858500 ' +
        '41=169458500';
      Income: '11=237530000 14=237530000 15=169458500 16=40000 18=169418500 19=68111500 22=68111500'),
    (FileName: '05-grocery'; TradeName: '한국마트'; Industry: '도소매/음식료품소매'; IndustryCode: '522071'; Stock: '';
      Address: '세종 다정중앙로'; VatType: vtGeneral; IncomeType: 40; ScaleGroup: sgTrade;
      Entries: '''
        2026-01-02|sales|마트매출||428000|25800|Card|Card|
        2026-01-02|sales|마트매출||180000|10700|CashReceipt|Cash|
        2026-01-02|sales|마트매출||170000|10300|None|Cash|
        2026-01-02|goods|음료수매입|성한유통|150000|15000|TaxInvoice|Cash|
        2026-01-02|goods|우유매입|세종우유|100000|0|Invoice|Cash|
        2026-01-02|goods|청과매입|서울청과|200000|0|Invoice|Cash|
        2026-01-02|goods|라면매입|대신상회|300000|30000|TaxInvoice|Cash|
        2026-01-03|sales|마트매출||326000|18600|Card|Card|
        2026-01-03|sales|마트매출||120000|9300|CashReceipt|Cash|
        2026-01-03|sales|마트매출||92000|5800|None|Cash|
        2026-01-03|tax|전기요금|한국전력|160000|16000|TaxInvoice|Cash|
        2026-01-03|rent|1월 임차료|해성빌딩|1500000|150000|TaxInvoice|Cash|
        2026-01-03|rent|1월 관리비|해성빌딩|300000|30000|TaxInvoice|Cash|
        2026-01-03|tax|수도요금|수도사업소|30000|0|None|Cash|
        2026-01-03|other_expense|전화요금|한국통신|35000|3500|TaxInvoice|Cash|
        2026-01-03|salary|직원급여|김나나|1900000|0|None|Cash|
        2026-01-03|welfare|직원 건강보험료|건강보험공단|75000|0|None|Cash|
        2026-12-31|sales|생략된 거래||227010000|13620800|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|goods|생략된 거래||139850000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|salary|생략된 거래||22100000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|tax|생략된 거래||3487000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|rent|생략된 거래||19800000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|welfare|생략된 거래||778000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|other_expense|생략된 거래||468000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        ''';
      Assets: '''
        냉장 쇼케이스|Fixture|2024-01-20|16000000|0||DecliningBalance|11177584||2174910
        ''';
      Adjustments: '''
        IncomeAdd|신용카드 발행세액공제|2799030
        ''';
      Expenses:
        '11=228326000 13=228326000 15=140600000 17=140600000 25=24000000 26=3677000 27=21600000 31=2174910 ' +
        '35=853000 39=503000 40=52807910 41=193407910';
      Income: '11=228326000 13=2799030 14=231125030 15=193407910 18=193407910 19=37717120 22=37717120'),
    (FileName: '06-motel'; TradeName: '한국모텔'; Industry: '숙박/여관업'; IndustryCode: '551002'; Stock: '';
      Address: '서울 강서 발산'; VatType: vtGeneral; IncomeType: 40; ScaleGroup: sgIndustry;
      Entries: '''
        2026-01-01|sales|모텔매출||500000|50000|Card|Card|
        2026-01-01|sales|모텔매출||200000|20000|CashReceipt|Cash|
        2026-01-01|sales|모텔매출||120000|12000|None|Cash|
        2026-01-02|other_expense|소독비|형제소독|50000|0|Card|Card|
        2026-01-02|fee|세탁비|대진세탁|200000|20000|TaxInvoice|Cash|
        2026-01-02|tax|수도요금|수도사업소|150000|0|None|Cash|
        2026-01-02|sales|모텔매출||300000|30000|Card|Card|
        2026-01-02|sales|모텔매출||100000|10000|CashReceipt|Cash|
        2026-01-02|sales|모텔매출||160000|16000|None|Cash|
        2026-01-02|tax|전기요금|한국전력|380000|38000|TaxInvoice|Cash|
        2026-01-03|interest|대출이자(1월)|서울은행|1000000|0|None|Cash|
        2026-01-03|supplies|수건 100장|송정타올|200000|20000|Card|Card|
        2026-01-03|fee|숙박앱수수료|소리투어|71000|7100|TaxInvoice|Cash|
        2026-01-03|other_expense|인터넷요금|한국통신|250000|25000|TaxInvoice|Cash|
        2026-01-03|sales|모텔매출||160000|16000|Card|Card|
        2026-01-03|sales|모텔매출||100000|10000|CashReceipt|Cash|
        2026-01-03|sales|모텔매출||180000|18000|None|Cash|
        2026-01-03|salary|직원급여|강하나|1500000|0|None|Cash|
        2026-01-03|salary|직원급여|정하늘|1500000|0|None|Cash|
        2026-01-03|welfare|직원 건강보험료|건강보험공단|100000|0|None|Cash|
        2026-12-31|sales|생략된 거래||129430000|12943000|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|salary|생략된 거래||33000000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|tax|생략된 거래||7935000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|interest|생략된 거래||11000000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|fee|생략된 거래||15564000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|supplies|생략된 거래||12181000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|welfare|생략된 거래||1730000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|other_expense|생략된 거래||8273000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        ''';
      Assets: '''
        CCTV|Fixture|2026-01-03|3000000|300000|대성전자|DecliningBalance|0||1353000
        CCTV(2015년 구입)|Fixture|2015-04-05|4000000|0||DecliningBalance|3999000|2026-01-03|0
        ''';
      Adjustments: '''
        IncomeAdd|신용카드 발행세액공제|1396850
        ''';
      Expenses:
        '11=131250000 13=131250000 25=36000000 26=8465000 28=12000000 31=1353000 33=15835000 34=12381000 ' +
        '35=1830000 39=8573000 40=96437000 41=96437000';
      Income: '11=131250000 13=1396850 14=132646850 15=96437000 18=96437000 19=36209850 22=36209850'),
    (FileName: '07-korean-restaurant'; TradeName: '한국보쌈'; Industry: '음식/한식일반음식점'; IndustryCode: '552101'; Stock: '';
      Address: '서울 마포 상암'; VatType: vtGeneral; IncomeType: 40; ScaleGroup: sgIndustry;
      Entries: '''
        2026-01-04|sales|식당매출||358000|35800|Card|Card|
        2026-01-04|sales|식당매출||150000|15000|CashReceipt|Cash|
        2026-01-04|sales|식당매출||220000|22000|None|Cash|
        2026-01-05|goods|돼지고기구입|하남정육점|500000|0|Invoice|Cash|
        2026-01-05|tax|수도요금|수도사업소|60000|0|None|Cash|
        2026-01-05|goods|야채구입|서울상회|70000|0|Invoice|Cash|
        2026-01-05|sales|식당매출||431000|43100|Card|Card|
        2026-01-05|sales|식당매출||80000|8000|CashReceipt|Cash|
        2026-01-05|sales|식당매출||192000|19200|None|Cash|
        2026-01-06|tax|전기요금|한국전력|120000|12000|TaxInvoice|Cash|
        2026-01-06|rent|1월 임차료|나라빌딩|1200000|120000|TaxInvoice|Cash|
        2026-01-06|fee|배달앱수수료|1등배달|106000|10600|TaxInvoice|Cash|
        2026-01-06|supplies|식기구입|대한그릇|82000|8200|Card|Card|
        2026-01-06|other_expense|전화요금|한국통신|47000|4700|TaxInvoice|Cash|
        2026-01-06|salary|직원급여|강하나|1500000|0|None|Cash|
        2026-01-06|welfare|직원 건강보험료|건강보험공단|50000|0|None|Cash|
        2026-12-31|sales|생략된 거래||126819000|13681900|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|goods|생략된 거래||50405500|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|salary|생략된 거래||18500000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|tax|생략된 거래||2456000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|rent|생략된 거래||13200000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|fee|생략된 거래||869000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|supplies|생략된 거래||242000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|welfare|생략된 거래||803000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|other_expense|생략된 거래||467000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        ''';
      Assets: '''
        열풍기|Fixture|2026-01-06|1500000|150000|나래전자|DecliningBalance|0||676500
        ''';
      Adjustments: '''
        IncomeAdd|신용카드 발행세액공제|1394900
        ExpenseExclude|의제매입세액 공제|3710000
        ''';
      Expenses:
        '11=128250000 13=128250000 15=50975500 17=50975500 25=20000000 26=2636000 27=14400000 31=676500 ' +
        '33=975000 34=324000 35=853000 39=514000 40=40378500 41=91354000';
      Income: '11=128250000 13=1394900 14=129644900 15=91354000 16=3710000 18=87644000 19=42000900 22=42000900'),
    (FileName: '08-freight-truck'; TradeName: '한국화물'; Industry: '운수업/개인 화물 자동차 운송업'; IndustryCode: '602310'; Stock: '';
      Address: '수원 권선 곡선로'; VatType: vtGeneral; IncomeType: 40; ScaleGroup: sgIndustry;
      Entries: '''
        2026-01-02|vehicle|유류비|한국주유소|350000|35000|Card|Card|
        2026-01-03|vehicle|고속도로통행료|한국도로공사|25000|0|None|Cash|
        2026-01-04|sales|운송매출|수원텍스타일|900000|90000|TaxInvoice|Cash|
        2026-01-05|tax|신호위반 과태료|수원서부경찰서|80000|0|None|Cash|
        2026-01-05|vehicle|타이어 교체|대한카센터|600000|60000|Card|Card|
        2026-01-06|vehicle|유류비|아시아주유소|200000|20000|TaxInvoice|Cash|
        2026-01-07|sales|운송매출|대성물산|1000000|100000|TaxInvoice|Cash|
        2026-01-07|other_expense|휴대전화요금|을지텔레콤|53000|5300|TaxInvoice|Cash|
        2026-01-08|tax|화물협회 1월 회비|경기도개별화물협회|10000|0|None|Cash|
        2026-01-08|vehicle|1월 주차요금|권선구청|80000|0|None|Cash|
        2026-01-09|sales|운송매출|경기의류|600000|60000|TaxInvoice|Cash|
        2026-01-09|entertainment|대성물산 접대|수원갈비|200000|0|None|Cash|
        2026-12-31|sales|생략된 거래||83720000|8372000|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|tax|생략된 거래||1130000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|entertainment|생략된 거래||760000|0|Card|Card|국세청 사례에서 생략된 거래의 합계
        2026-12-31|vehicle|생략된 거래||40325300|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|other_expense|생략된 거래||2708000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        ''';
      Assets: '''
        2.5톤 트럭(02가12**)|Vehicle|2024-01-10|40000000|0||DecliningBalance|27943960||5437274
        ''';
      Adjustments: '''
        IncomeAdd|유가보조금|1040000
        ExpenseExclude|신호위반 과태료|80000
        ExpenseExclude|증빙 없는 기업업무추진비|200000
        ''';
      Expenses:
        '11=86220000 13=86220000 26=1220000 29=960000 31=5437274 32=41580300 39=2761000 40=51958574 ' +
        '41=51958574';
      Income: '11=86220000 13=1040000 14=87260000 15=51958574 16=280000 18=51678574 19=35581426 22=35581426'),
    (FileName: '09-building-lease'; TradeName: '한국빌딩'; Industry: '부동산임대/비주거용건물임대'; IndustryCode: '701201'; Stock: '';
      Address: '서울 관악 봉천'; VatType: vtGeneral; IncomeType: 30; ScaleGroup: sgService;
      Entries: '''
        2026-01-05|sales|임대료수입(1층)|동동마트|2000000|200000|TaxInvoice|Cash|
        2026-01-05|sales|관리비수입 (1층)|동동마트|200000|20000|TaxInvoice|Cash|
        2026-01-08|other_expense|안전진단비|동서건설산업|2000000|200000|TaxInvoice|Cash|
        2026-01-10|fee|청소용역비|강원용역|150000|15000|TaxInvoice|Cash|
        2026-01-12|supplies|형광등 10개|대신조명|40000|4000|TaxInvoice|Cash|
        2026-01-14|sales|임대료수입(2층)|한솔학원|1800000|180000|TaxInvoice|Cash|
        2026-01-14|sales|관리비수입 (2층)|한솔학원|150000|15000|TaxInvoice|Cash|
        2026-01-20|fee|중개수수료|대박부동산|500000|50000|CashReceipt|Cash|
        2026-01-20|sales|임대료수입(3층)|바른 필라테스|1500000|150000|TaxInvoice|Cash|
        2026-01-20|sales|관리비수입 (3층)|바른 필라테스|150000|15000|TaxInvoice|Cash|
        2026-01-20|other_expense|방수공사비|대성설비|7200000|720000|TaxInvoice|Cash|
        2026-01-25|tax|전기요금|한국전력|45000|4500|TaxInvoice|Cash|
        2026-01-25|interest|대출이자(1월)|서울은행|600000|0|None|Cash|
        2026-12-31|sales|생략된 거래||63800000|6380000|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|tax|생략된 거래||575000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|interest|생략된 거래||6600000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|fee|생략된 거래||1650000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|supplies|생략된 거래||230000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|other_expense|생략된 거래||1200000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        ''';
      Assets: '';
      Adjustments: '''
        IncomeAdd|임대보증금 간주임대료|1250000
        ''';
      Expenses:
        '11=69600000 13=69600000 26=620000 28=7200000 33=2300000 34=270000 39=10400000 40=20790000 ' +
        '41=20790000';
      Income: '11=69600000 13=1250000 15=20790000 18=20790000 19=50060000 22=50060000 14=70850000'),
    (FileName: '10-taekwondo'; TradeName: '한국태권도'; Industry: '교육서비스/태권도교육기관'; IndustryCode: '809014'; Stock: '';
      Address: '서울 양천 신정'; VatType: vtExempt; IncomeType: 40; ScaleGroup: sgService;
      Entries: '''
        2026-01-06|advertising|전단지인쇄|건국인쇄|55000|0|TaxInvoice|Cash|
        2026-01-07|goods|도복 10벌|한일스포츠|165000|0|Card|Card|
        2026-01-07|vehicle|통학차량 유류비|서해주유소|110000|0|Card|Card|
        2026-01-10|sales|수강료수입||4200000|0|CashReceipt|Cash|
        2026-01-10|sales|수강료수입||1680000|0|Card|Card|
        2026-01-10|sales|도복매출||270000|0|None|Cash|
        2026-01-13|supplies|줄넘기 20개|소리문구|22000|0|Card|Card|
        2026-01-20|fee|정수기관리|해피정수기|33000|0|Card|Card|
        2026-01-24|rent|1월 임차료|대성빌딩|880000|0|TaxInvoice|Cash|
        2026-01-24|rent|1월 관리비|대성빌딩|55000|0|TaxInvoice|Cash|
        2026-01-25|tax|1월 전기요금|한국전력|43000|0|TaxInvoice|Cash|
        2026-01-25|salary|직원급여|한태양|1600000|0|None|Cash|
        2026-01-25|salary|차량도우미 급여|정고운|500000|0|None|Cash|
        2026-01-26|welfare|직원 건강보험료|건강보험공단|43000|0|None|Cash|
        2026-01-27|other_expense|태권도협회비|양천구 태권도협회|50000|0|None|Cash|
        2026-01-28|vehicle|자동차보험료|대성화재|270000|0|None|Cash|
        2026-12-31|sales|생략된 거래||66200000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|goods|생략된 거래||2245000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|salary|생략된 거래||24100000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|tax|생략된 거래||574000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|rent|생략된 거래||10285000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|vehicle|생략된 거래||830000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|fee|생략된 거래||368000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|welfare|생략된 거래||648000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|advertising|생략된 거래||55000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|other_expense|생략된 거래||526000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|supplies|생략된 거래||-22000|0|None|Cash|국세청 사례의 연간 합계에 없는 금액
        ''';
      Assets: '''
        승합차(71마****)|Vehicle|2024-07-06|25000000|0||DecliningBalance|14369987||4794136
        ''';
      Adjustments: '';
      Expenses:
        '11=72350000 13=72350000 15=2410000 17=2410000 25=26200000 26=617000 27=11220000 31=4794136 ' +
        '32=1210000 33=401000 35=691000 37=110000 39=576000 40=45819136 41=48229136';
      Income: '11=72350000 14=72350000 15=48229136 18=48229136 19=24120864 22=24120864'),
    (FileName: '11-car-repair'; TradeName: '한국카센터'; Industry: '서비스/자동차수리'; IndustryCode: '922202'; Stock: '';
      Address: '세종 장군면'; VatType: vtSimple; IncomeType: 40; ScaleGroup: sgService;
      Entries: '''
        2026-01-04|sales|차량정비수입||350000|0|Card|Card|
        2026-01-04|sales|차량정비수입||100000|0|CashReceipt|Cash|
        2026-01-04|sales|차량정비수입||130000|0|None|Cash|
        2026-01-05|rent|1월 임차료|세종빌딩|770000|0|TaxInvoice|Cash|
        2026-01-05|tax|수도요금|수도사업소|50000|0|None|Cash|
        2026-01-05|supplies|엔진오일|한일유통|352000|0|TaxInvoice|Cash|
        2026-01-06|sales|차량정비수입||420000|0|Card|Card|
        2026-01-06|sales|차량정비수입||180000|0|CashReceipt|Cash|
        2026-01-06|sales|차량정비수입||70000|0|None|Cash|
        2026-01-07|supplies|차량부품|중앙상사㈜|1903000|0|TaxInvoice|Cash|
        2026-01-07|tax|전기요금|한국전력|83600|0|TaxInvoice|Cash|
        2026-01-07|tax|주차위반 과태료|세종시청|60000|0|None|Cash|
        2026-01-07|salary|직원급여|이강산|1500000|0|None|Cash|
        2026-01-07|welfare|직원 건강보험료|건강보험공단|50000|0|None|Cash|
        2026-01-07|other_income|일자리안정자금|근로복지공단|30000|0|None|Cash|
        2026-12-31|sales|생략된 거래||70020000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|other_income|생략된 거래||330000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|salary|생략된 거래||16500000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|tax|생략된 거래||2449400|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|rent|생략된 거래||8470000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|supplies|생략된 거래||19198000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|welfare|생략된 거래||776000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        ''';
      Assets: '''
        타이어탈착기|Machine|2026-01-07|8250000|0|㈜대진기계|DecliningBalance|0||3720750
        타이어탈착기(2015년 구입)|Machine|2015-03-05|7820000|0||DecliningBalance|7819000|2026-01-07|0
        ''';
      Adjustments: '''
        ExpenseExclude|주차위반 과태료|60000
        ExpenseAdd|부가가치세 납부액|321000
        ''';
      Expenses:
        '11=71270000 12=360000 13=71630000 25=18000000 26=2643000 27=9240000 31=3720750 34=21453000 ' +
        '35=826000 40=55882750 41=55882750';
      Income: '11=71630000 14=71630000 15=55882750 16=60000 17=321000 18=56143750 19=15486250 22=15486250'),
    (FileName: '12-karaoke'; TradeName: '송송노래방'; Industry: '서비스/노래연습장'; IndustryCode: '924903'; Stock: '';
      Address: '서울 송파 방이'; VatType: vtSimple; IncomeType: 40; ScaleGroup: sgService;
      Entries: '''
        2026-01-02|sales|노래방수입||630000|0|Card|Card|
        2026-01-02|sales|노래방수입||100000|0|CashReceipt|Cash|
        2026-01-02|sales|노래방수입||161000|0|None|Cash|
        2026-01-03|rent|노래방임차료|한국빌딩|990000|0|TaxInvoice|Cash|
        2026-01-04|tax|수도요금|수도사업소|50000|0|None|Cash|
        2026-01-04|goods|음료수매입|경기음료|220000|0|TaxInvoice|Cash|
        2026-01-05|sales|노래방수입||835000|0|Card|Card|
        2026-01-05|sales|노래방수입||50000|0|CashReceipt|Cash|
        2026-01-05|sales|노래방수입||101000|0|None|Cash|
        2026-01-05|tax|전기요금|한국전력|220000|0|TaxInvoice|Cash|
        2026-01-05|advertising|전단지인쇄|건국인쇄|55000|0|TaxInvoice|Cash|
        2026-01-07|other_expense|노래방반주기(NO.5)수리|대한전자|77000|0|TaxInvoice|Cash|
        2026-01-07|tax|심야영업 단속 과태료|송파구청|300000|0|None|Cash|
        2026-01-07|salary|직원급여|최성실|1500000|0|None|Cash|
        2026-01-07|welfare|직원 건강보험료|건강보험공단|50000|0|None|Cash|
        2026-12-31|sales|생략된 거래||65393000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|goods|생략된 거래||2480000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|salary|생략된 거래||18500000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|tax|생략된 거래||3171000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|rent|생략된 거래||13530000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|welfare|생략된 거래||633000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|advertising|생략된 거래||553000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|other_expense|생략된 거래||75000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        ''';
      Assets: '''
        노래방반주기(NO.8)|Fixture|2026-01-06|1430000|0|라라미디어|DecliningBalance|0||644930
        노래방반주기(NO.1)|Fixture|2016-03-05|1320000|0||DecliningBalance|1319000|2026-01-06|0
        ''';
      Adjustments: '''
        ExpenseExclude|심야영업단속 과태료|300000
        ExpenseAdd|부가가치세 납부액|278000
        ''';
      Expenses:
        '11=67270000 13=67270000 15=2700000 17=2700000 25=20000000 26=3741000 27=14520000 31=644930 ' +
        '35=683000 37=608000 39=152000 40=40348930 41=43048930';
      Income: '11=67270000 14=67270000 15=43048930 16=300000 17=278000 18=43026930 19=24243070 22=24243070'),
    (FileName: '13-academy-teacher'; TradeName: '김한국'; Industry: '인적용역/학원강사'; IndustryCode: '940903'; Stock: '';
      Address: ''; VatType: vtExempt; IncomeType: 40; ScaleGroup: sgService;
      Entries: '''
        2026-01-07|vehicle|유류비|대성주유소|77000|0|Card|Card|
        2026-01-12|other_expense|교재제작|나라인쇄|330000|0|TaxInvoice|Cash|
        2026-01-15|other_expense|강의참고자료 구입|목동문고|200000|0|Card|Card|
        2026-01-20|vehicle|정기주차료|대림빌딩|165000|0|Card|Card|
        2026-01-21|sales|강사료수입 1월분|대치학원|3600000|0|None|Cash|
        2026-01-21|advertising|프로필 사진 촬영|행운사진관|220000|0|Card|Card|
        2026-01-23|sales|강사료수입 1월분|송림학원|2300000|0|None|Cash|
        2026-01-25|other_expense|휴대전화요금|한성텔레콤|63000|0|None|Cash|
        2026-01-25|tax|자동차세|양천구청|30000|0|None|Cash|
        2026-01-25|tax|주차위반 과태료|양천구청|60000|0|None|Cash|
        2026-01-25|other_expense|교재제작보조|이소미|500000|0|None|Cash|
        2026-01-27|vehicle|자동차보험료|대일화재|300000|0|None|Cash|
        2026-12-31|sales|생략된 거래||56737000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|tax|생략된 거래||380000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|vehicle|생략된 거래||3848000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        2026-12-31|other_expense|생략된 거래||8541000|0|None|Cash|국세청 사례에서 생략된 거래의 합계
        ''';
      Assets: '''
        경차(56라1234)|Vehicle|2024-01-06|20000000|0||DecliningBalance|13971980||2718637
        ''';
      Adjustments: '''
        ExpenseExclude|주차위반 과태료|60000
        ''';
      Expenses:
        '11=62637000 13=62637000 26=470000 31=2718637 32=4390000 37=220000 39=9634000 40=17432637 ' +
        '41=17432637';
      Income: '11=62637000 14=62637000 15=17432637 16=60000 18=17372637 19=45264363 22=45264363')
  );

  EvidenceWords: array[TEvidence] of string = ('TaxInvoice', 'Invoice', 'Card', 'CashReceipt', 'Receipt', 'None');
  PaymentWords: array[TPayment] of string = ('Cash', 'Credit', 'Card', 'Transfer');
  AssetKindWords: array[TAssetKind] of string =
    ('Building', 'Vehicle', 'Fixture', 'Machine', 'Intangible', 'Land', 'Other');
  MethodWords: array[TDepreciationMethod] of string = ('None', 'StraightLine', 'DecliningBalance');
  AdjustmentWords: array[TAdjustmentKind] of string =
    ('IncomeExclude', 'IncomeAdd', 'ExpenseExclude', 'ExpenseAdd', 'DonationOver', 'DonationCarry');

function CaseCount: Integer;
begin
  Result := Length(Cases);
end;

function CaseBookOf(AIndex: Integer): TCaseBook;
begin
  Result := Cases[AIndex];
end;

function LinesOf(const AText: string): TArray<string>;
begin
  Result := nil;
  for var Line in AText.Replace(#13, '').Split([#10]) do
    if Trim(Line) <> '' then
      Result := Result + [Line];
end;

function PrintedLine(const ALines: string; ANumber: Integer): Int64;
begin
  for var Pair in ALines.Split([' ']) do
    if Pair.StartsWith(IntToStr(ANumber) + '=') then
      Exit(StrToInt64(Pair.Substring(Pos('=', Pair))));
  Result := 0;
end;

function WordIndex(const AWords: array of string; const AWord: string): Integer;
begin
  for var I := 0 to High(AWords) do
    if AWords[I] = AWord then
      Exit(I);
  raise EConvertError.Create('case books: unknown word ' + AWord);
end;

procedure WriteAsset(AStore: TLedgerStore; ALedgerId: Int64; const AFields: TArray<string>);
begin
  var Asset := Default(TAsset);
  Asset.LedgerId := ALedgerId;
  Asset.AssetName := AFields[0];
  Asset.Kind := TAssetKind(WordIndex(AssetKindWords, AFields[1]));
  Asset.AcquiredOn := AFields[2];
  Asset.Cost := StrToInt64(AFields[3]);
  Asset.Method := TDepreciationMethod(WordIndex(MethodWords, AFields[6]));
  Asset.LifeYears := 5;
  Asset.OpeningAccumulated := StrToInt64(AFields[7]);
  if Asset.OpeningAccumulated > 0 then
    Asset.OpeningYear := CaseYear;

  var Deal := Default(TAssetDeal);
  Deal.PartnerName := AFields[5];
  Deal.Vat := StrToInt64(AFields[4]);
  Deal.Evidence := evTaxInvoice;
  AStore.SaveAsset(Asset, Deal);

  if AFields[8] <> '' then
  begin
    var Scrapped := Default(TAssetDeal);
    Scrapped.Evidence := evNone;
    AStore.DisposeAsset(Asset.Id, AFields[8], 0, Scrapped);
  end;
  if AFields[9] <> '0' then
    AStore.BookDepreciation(Asset.Id, CaseYear, StrToInt64(AFields[9]));
end;

function WriteCaseBook(AStore: TLedgerStore; const ACase: TCaseBook): Int64;
begin
  var Business := Default(TBusiness);
  Business.TradeName := ACase.TradeName;
  Business.Address := ACase.Address;
  { no case book tells the day; before the oldest asset }
  Business.OpenedOn := '2015-01-01';
  Business.VatType := ACase.VatType;
  Business.SmallBusiness := True;
  AStore.SaveBusiness(Business);

  var Ledger := Default(TLedger);
  Ledger.BusinessId := Business.Id;
  Ledger.IncomeType := ACase.IncomeType;
  Ledger.Industry := ACase.Industry;
  Ledger.IndustryCode := ACase.IndustryCode;
  Ledger.ScaleGroup := ACase.ScaleGroup;
  AStore.SaveLedger(Ledger);
  Result := Ledger.Id;

  for var Line in LinesOf(ACase.Entries) do
  begin
    var Fields := Line.Split(['|']);
    var Entry := Default(TEntry);
    Entry.LedgerId := Result;
    Entry.EntryDate := Fields[0];
    Entry.AccountCode := Fields[1];
    Entry.Kind := AccountOf(Fields[1]).Kind;
    Entry.Description := Fields[2];
    Entry.PartnerName := Fields[3];
    Entry.Amount := StrToInt64(Fields[4]);
    Entry.Vat := StrToInt64(Fields[5]);
    Entry.Evidence := TEvidence(WordIndex(EvidenceWords, Fields[6]));
    Entry.Payment := TPayment(WordIndex(PaymentWords, Fields[7]));
    Entry.Memo := Fields[8];
    AStore.SaveEntry(Entry);
  end;

  for var Line in LinesOf(ACase.Assets) do
    WriteAsset(AStore, Result, Line.Split(['|']));

  for var Line in LinesOf(ACase.Adjustments) do
  begin
    var Fields := Line.Split(['|']);
    var Adjustment := Default(TAdjustment);
    Adjustment.Kind := TAdjustmentKind(WordIndex(AdjustmentWords, Fields[0]));
    Adjustment.Reason := Fields[1];
    Adjustment.Amount := StrToInt64(Fields[2]);
    AStore.AddAdjustment(Result, CaseYear, Adjustment);
  end;

  if ACase.Stock <> '' then
  begin
    var Fields := ACase.Stock.Split(['|']);
    var Stock := EmptyInventory;
    Stock.GoodsOpening := StrToInt64(Fields[0]);
    Stock.GoodsClosing := StrToInt64(Fields[1]);
    AStore.SaveInventory(Result, CaseYear, Stock);
  end;
end;

end.
