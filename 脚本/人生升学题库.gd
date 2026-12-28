extends RefCounted
## 原创小游戏题；不是官方考试、资格证题库或招生分数标准。
const Q := {
	"语文":["《不积跬步，无以至千里》强调？","逐步积累","依赖偶然","一蹴而就"],
	"数学":["数列 3, 7, 11, ... 第5项？","19","21","15"],
	"英语":["Although he was tired, he studied. Although 表示？","让步","并列","原因"],
	"物理":["静止小车以 2 m/s² 匀加速 3s，末速度？","6 m/s","5 m/s","9 m/s"],
	"历史":["研究历史事件时，可靠做法？","交叉核对史料","只看传闻","先确定答案"],
	"化学":["纯水的化学式？","H₂O","CO₂","O₂"],
	"生物":["植物利用光能合成有机物的过程？","光合作用","蒸腾作用","沉积作用"],
	"政治":["获取公共信息时，怎样更负责？","核对可靠来源","传播未核实消息","只看标题"],
	"地理":["等高线越密集，一般表示？","坡度越陡","海拔恒定","坡度越平"],
	"语法":["The books ___ on the desk. 选正确动词。","are","is","am"],
	"阅读":["A library is a place for reading. 主旨？","图书馆用途","交通方式","天气变化"],
	"词义":["Improve 的意思？","改善","忘记","删除"],
	"表格":["表格中 SUM(2,3,4) 的结果？","9","10","8"],
	"逻辑":["若 A=true, B=false，则 A AND B？","false","true","0.5"],
	"信息":["编辑文件前，最稳妥的操作？","保留备份","覆盖原文件","删除版本"],
	"算法":["输入3与5，a*b 的结果？","15","8","2"],
	"研究":["比较两种方案效果，最合适的做法？","保持其余条件一致","改变所有变量","只挑有利结果"],
	"机械":["两个孔中心间隔12、6，差值？","6","18","72"],
	"管理":["商品收入80，成本60，差额？","20","140","120"],
	"函数":["f(x)=2x+3，f(4)=？","11","9","14"],
}
static func make(kind:String,electives:Array,major:String,seed:int)->Array:
	var keys:Array
	match kind:
		"模考": keys=["语文","数学","英语"]+(electives if electives.size()==3 else ["物理","化学","地理"])
		"校内英语水平证":keys=["英语","语法","阅读","词义"]
		"校内计算机实训证":keys=["表格","逻辑","信息","算法"]
		_:keys=["研究","函数","英语",{"机械工程":"机械","计算机":"算法","工商管理":"管理"}.get(major,"数学")]
	var out:Array=[]
	for i in keys.size():
		var row:Array=Q[keys[i]]
		var opt:Array=[row[1],row[2],row[3]]
		var rotation:=posmod(seed+i*7,3)
		for r in rotation:opt.push_back(opt.pop_front())
		out.append({"sub":keys[i],"text":row[0],"options":opt,"answer":opt.find(row[1])})
	return out
