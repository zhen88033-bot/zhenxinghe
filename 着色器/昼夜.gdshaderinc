// 脚本/昼夜.gd 每帧写这些值；默认值在 项目设置 → 着色器全局量，都是深夜，所以编辑器里看到的是夜景
global uniform vec3 day_sun_dir;   // 指向太阳
global uniform vec3 day_sun;       // 日光颜色，太阳落山后是 0
global uniform vec3 day_zenith;    // 头顶的天色
global uniform vec3 day_horizon;   // 天边的天色
global uniform vec3 day_glow;      // 朝霞、晚霞
global uniform vec3 day_cloud;     // 云被照亮的颜色
global uniform float star_night;   // 1 满天星，0 看不见星
global uniform float star_dream;   // 1 枕河入梦，天上是星河；0 醒着，是真实的夜空
global uniform mat3 sky_turn;      // 把赤道坐标转成地面上看的方向，随时辰转
