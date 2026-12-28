extends RefCounted
## 各行各业的岗位，只有数据。编号跟 行业体系设计.md 第 4 节一致；做到哪个行业才在这儿加哪一行。
## grade 工种档：力气活 1.0，熟练工 1.3，要证的 1.6，专业技术 2.0。base 来上一班就有的底薪，full 做几件算足工。
const JOBS := {
	"早点帮工": {"trade":"H1","grade":1.0,"base":45,"full":6,"age":18,"uniform":"餐饮工服","from":4.5,"to":21.0},
	"餐厅帮厨": {"trade":"H2","grade":1.3,"base":45,"full":6,"age":18,"uniform":"餐饮工服","from":9.0,"to":22.0},
	"饮品店员": {"trade":"H3","grade":1.0,"base":45,"full":6,"age":18,"uniform":"餐饮工服","from":7.0,"to":22.0},
	"食堂帮工": {"trade":"H4","grade":1.0,"base":45,"full":6,"age":18,"uniform":"餐饮工服","from":6.0,"to":20.0},
	"宾馆服务员": {"trade":"H5","grade":1.0,"base":45,"full":6,"age":18,"uniform":"宾馆工服","from":0.0,"to":24.0},
	"工地小工": {"trade":"E1","grade":1.0,"base":45,"full":6,"age":18,"uniform":"车间安全帽","from":7.0,"to":18.0},
	"道路工": {"trade":"E2","grade":1.0,"base":45,"full":4,"age":18,"uniform":"车间安全帽","from":7.0,"to":18.0},
	"装修工": {"trade":"E3","grade":1.3,"base":45,"full":4,"age":18,"uniform":"车间蓝衣","from":7.0,"to":18.0},
	"分拣员": {"trade":"G1", "grade":1, "base":45, "full":12, "age":18, "uniform":"物流员", "from":6.0, "to":22.0},
	"货车司机": {"trade":"G1", "grade":1.6, "base":45, "full":3, "age":18, "uniform":"物流员", "from":6.0, "to":22.0},
	"快递员": {"trade":"G1", "grade":1, "base":45, "full":4, "age":18, "uniform":"物流员", "from":6.0, "to":22.0},
	"外卖骑手": {"trade":"G1", "grade":1, "base":45, "full":4, "age":18, "uniform":"物流员", "from":6.0, "to":22.0},
	"公交司机": {"trade":"G2", "grade":1.6, "base":45, "full":1, "age":18, "uniform":"物流员", "from":5.0, "to":22.0},
	"出租车司机": {"trade":"G3", "grade":1.6, "base":45, "full":3, "age":18, "uniform":"物流员", "from":6.0, "to":22.0},
	"地铁站务员": {"trade":"G4", "grade":1.3, "base":45, "full":6, "age":18, "uniform":"物流员", "from":5.0, "to":24.0},
	"搬家工": {"trade":"G7", "grade":1, "base":45, "full":2, "age":18, "uniform":"物流员", "from":6.0, "to":22.0},
	"银行柜员": {"trade":"J1","grade":1.3,"base":45,"full":6,"age":18,"uniform":"银行柜员","from":9.0,"to":17.0},
	"物业维护员": {"trade":"K2","grade":1.3,"base":45,"full":4,"age":18,"uniform":"物业维护服","from":7.0,"to":19.0},
	"园林工": {"trade":"N2","grade":1.0,"base":45,"full":4,"age":18,"uniform":"园林服","from":7.0,"to":19.0},
	"美发助理": {"trade":"O1","grade":1.3,"base":45,"full":5,"age":18,"uniform":"美发工服","from":6.0,"to":24.0},
	"洗衣工": {"trade":"O2","grade":1.0,"base":45,"full":5,"age":18,"uniform":"洗衣工服","from":6.0,"to":24.0},
	"汽修学徒": {"trade":"O3","grade":1.3,"base":45,"full":4,"age":18,"uniform":"汽修工服","from":8.0,"to":19.0},
	"手机维修学徒": {"trade":"O4","grade":1.3,"base":45,"full":5,"age":18,"uniform":"防静电服","from":6.0,"to":24.0},
	"环卫工": {"trade":"N1", "grade":1.0, "base":45, "full":6, "age":18, "uniform":"环卫工", "from":4.5, "to":19.0},
	"广场店员": {"trade":"F3", "grade":1.0, "base":45, "full":3, "age":18, "uniform":"便利店店员", "from":7.0, "to":22.0, "bonus":true},
	"批发搬运工": {"trade":"F1", "grade":1.0, "base":45, "full":3, "age":18, "uniform":"便利店店员", "from":2.0, "to":12.0},
	"菜摊摊员": {"trade":"F2", "grade":1.0, "base":45, "full":3, "age":18, "uniform":"便利店店员", "from":6.0, "to":19.5},
	"夜班店员": {"trade":"F3", "grade":1.0, "base":45, "full":3, "age":18, "uniform":"便利店店员", "from":0.0, "to":24.0},
	"专柜导购": {"trade":"F4", "grade":1.3, "base":45, "full":3, "age":18, "uniform":"便利店店员", "from":10.0, "to":22.0},
	"生活馆店员": {"trade":"F5", "grade":1.0, "base":45, "full":3, "age":18, "uniform":"便利店店员", "from":10.0, "to":22.0},
	"商场值班员": {"trade":"F6", "grade":1.0, "base":45, "full":3, "age":18, "uniform":"便利店店员", "from":10.0, "to":22.0},
	"药房核对员": {"trade":"F7", "grade":1.3, "base":45, "full":3, "age":18, "uniform":"便利店店员", "from":9.0, "to":22.0},
	"五金站店员": {"trade":"F8", "grade":1.3, "base":45, "full":3, "age":18, "uniform":"便利店店员", "from":6.0, "to":23.0},
	"夜市摊员": {"trade":"F9", "grade":1.0, "base":45, "full":3, "age":18, "uniform":"便利店店员", "from":0.0, "to":24.0},
	"乳品工": {"trade":"C1", "grade":1.0, "base":45, "full":6, "age":18, "uniform":"车间白衣", "from":7.0, "to":23.0},
	"食品工": {"trade":"C2", "grade":1.0, "base":45, "full":6, "age":18, "uniform":"车间白衣", "from":7.0, "to":23.0},
	"缝纫工": {"trade":"C3", "grade":1.3, "base":45, "full":6, "age":18, "uniform":"车间蓝衣", "from":7.0, "to":23.0},
	"木工": {"trade":"C4", "grade":1.3, "base":45, "full":6, "age":18, "uniform":"车间蓝衣", "from":7.0, "to":23.0},
	"制坯工": {"trade":"C5", "grade":1.0, "base":45, "full":6, "age":18, "uniform":"车间安全帽", "from":7.0, "to":23.0},
	"车工": {"trade":"C6", "grade":1.3, "base":45, "full":6, "age":18, "uniform":"车间安全帽", "from":7.0, "to":23.0},
	"印刷工": {"trade":"C7", "grade":1.0, "base":45, "full":6, "age":18, "uniform":"车间蓝衣", "from":7.0, "to":23.0},
	"包装工": {"trade":"C8", "grade":1.0, "base":45, "full":6, "age":18, "uniform":"车间白衣", "from":7.0, "to":23.0},
	"装配工": {"trade":"C9", "grade":1.0, "base":45, "full":6, "age":18, "uniform":"防静电服", "from":7.0, "to":23.0},
	"石料场工": {"trade":"B1", "grade":1.0, "base":45, "full":6, "age":18, "uniform":"石料场工", "from":7.0, "to":18.0},
	"大棚工": {"trade":"A2", "grade":1.0, "base":45, "full":6, "age":18, "uniform":"农工", "from":5.0, "to":20.0},
	"牧场工": {"trade":"A4", "grade":1.3, "base":45, "full":6, "age":18, "uniform":"农工", "from":5.0, "to":20.0},
	"电厂巡检工": {"trade":"D1", "grade":1.3, "base":45, "full":6, "age":18, "uniform":"电厂工", "from":0.0, "to":24.0},
	"配电工": {"trade":"D3", "grade":1.3, "base":45, "full":6, "age":18, "uniform":"电力工", "from":7.0, "to":23.0},
	"管道工": {"trade":"D4", "grade":1.3, "base":45, "full":6, "age":18, "uniform":"水务工", "from":7.0, "to":20.0},
	"程序员": {"trade":"I1", "grade":2.0, "base":45, "full":4, "age":18, "uniform":"办公室职员", "from":8.0, "to":19.0},
	"通信维护员": {"trade":"I2", "grade":1.6, "base":45, "full":4, "age":18, "uniform":"防静电服", "from":8.0, "to":19.0},
	"机房技术员": {"trade":"I3", "grade":1.6, "base":45, "full":4, "age":18, "uniform":"防静电服", "from":8.0, "to":19.0},
	"审计助理": {"trade":"L1", "grade":1.6, "base":45, "full":4, "age":18, "uniform":"办公室职员", "from":8.0, "to":19.0},
	"律所助理": {"trade":"L1", "grade":1.6, "base":45, "full":4, "age":18, "uniform":"办公室职员", "from":8.0, "to":19.0},
	"招聘助理": {"trade":"L2", "grade":1.3, "base":45, "full":4, "age":18, "uniform":"办公室职员", "from":8.0, "to":19.0},
	"会展设计助理": {"trade":"L4", "grade":1.3, "base":45, "full":4, "age":18, "uniform":"办公室职员", "from":8.0, "to":19.0},
	"测绘助理": {"trade":"M1", "grade":1.6, "base":45, "full":4, "age":18, "uniform":"办公室职员", "from":8.0, "to":19.0},
	"教学助理": {"trade":"P2", "grade":1.3, "base":45, "full":3, "age":18, "uniform":"教学助理", "from":7.5, "to":17.5},
	"护理助理": {"trade":"Q1", "grade":1.3, "base":45, "full":3, "age":18, "uniform":"护理助理", "from":8.0, "to":18.0},
	"剧场助理": {"trade":"R2", "grade":1.0, "base":45, "full":3, "age":18, "uniform":"剧场助理", "from":10.0, "to":22.0, "bonus":true}}
const BONUS := 20          # 有研修证书的，标了 bonus 的岗位头三件每件多给
const PER_MINUTE := 20.0   # 一件活预计要几分钟（现实时间），一分钟给多少
const BASE_HOURS := 3.0    # 底薪攒满要上几个钟头（游戏里的）

## 干得越多手越熟，工钱跟着涨：头一天九成，一百二十件以后加到一倍四
static func craft(count: int) -> float: return lerpf(0.9,1.4,clampf(count/120.0,0,1))

static func pay(job: String, minutes: float, count: int) -> int:
	return roundi(PER_MINUTE*minutes*JOBS[job].grade*craft(count))
