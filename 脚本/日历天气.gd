extends RefCounted

const SEASON_START := [[3, 21], [6, 1], [9, 1], [11, 1]]

static func quarter(date: int) -> int:
	var d := Time.get_date_dict_from_unix_time(date * 86400)
	var md: int = d.month * 100 + d.day
	var q := 3
	for i in 4:
		if md >= SEASON_START[i][0] * 100 + SEASON_START[i][1]: q = i
	return q

static func offset(date: int,hour: float) -> float:
	return hour-[14.0,8.0,16.5][posmod(date,3)]

static func forecast(date: int,hour: float,preview := -1) -> int:
	var now_q := quarter(date)
	var t := offset(date,hour)
	var mode := preview
	if mode < 0:
		match now_q:
			0: mode = 1 if t >= 0 and t < 3 else 0
			1: mode = 3 if t >= 0 and t < 2 else (4 if t >= 2 and t < 4 else 2)
			2: mode = 5
			3: mode = 6 if t >= -3 and t < 3 else 7
	return mode
