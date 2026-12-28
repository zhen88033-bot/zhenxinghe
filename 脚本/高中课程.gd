extends RefCounted
## 游戏化高中分科课程与原创简题，题目只巩固基础知识；不模拟真实全国考试卷。
const TOPICS:Dictionary={"语文":["诗词意象与意境","议论文论证","文言句式"],"数学":["二次函数与最值","等差数列","向量与三角函数"],"英语":["阅读语境判断","非谓语动词","段落主旨"],"物理":["匀变速直线运动","机械能守恒","牛顿第二定律"],"化学":["物质的量","周期表与原子结构","化学平衡"],"生物":["遗传规律","细胞呼吸","生态系统"],"历史":["古代制度演变","工业革命与社会","史料辨析"],"地理":["地球运动","城市功能分区","气候与地形"],"道德与法治":["权利与义务","经济生活","社会参与"]}
static func topic(course:String,n:int)->String:
	var list:Array=TOPICS.get(course,["复习与错题整理","基础知识","课堂讨论"])
	return list[posmod(n,list.size())]
static func question(sub:String,rng:RandomNumberGenerator)->Dictionary:
	var label:=""
	var answer:=""
	var wrong:Array=[]
	match sub:
		"数学":
			var a:=rng.randi_range(2,9);var b:=rng.randi_range(2,7);var n:=rng.randi_range(4,9)
			label="等差数列首项%d、公差%d，第%d项为？"%[a,b,n]
			answer=str(a+(n-1)*b);wrong=[str(a+n*b),str(a+(n-2)*b)]
		"理科":
			var a:=rng.randi_range(2,6);var t:=rng.randi_range(2,5)
			label="物体从静止以%d m/s²匀加速%d秒，末速度？"%[a,t]
			answer="%d m/s"%(a*t);wrong=["%d m/s"%(a+t)," %d m/s"%(a*t+2)]
		"英语":
			label="Although it was raining, they continued walking. Although 表示？"
			answer="让步关系";wrong=["因果关系","并列关系"]
		"语文":
			label="「不积跬步，无以至千里」主要强调什么？"
			answer="长期积累";wrong=["速度至上","依赖偶然"]
		_:
			label="研究一件历史事件时，哪种做法更可靠？"
			answer="交叉核对不同史料";wrong=["只信单一传闻","先定结论再找材料"]
	var options:Array=[answer]+wrong
	options.shuffle()
	return {"text":label,"options":options,"answer":options.find(answer),"sub":sub}
