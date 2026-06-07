# 方案输出模板

> 使用此模板输出每个解题方案。方案A/B/C 均按此结构，保证输出一致性。
> 标题格式：`方案[A/B/C]—[稳健/创新/折中]：[方案名称]`

---

## 方案 [A/B/C]—[稳健/创新/折中]：[方案名称]

### 1. 方案名称
（一句话概括，10字以内最佳）

### 2. 核心思路
（200字以内，阐述方案的整体思路和关键创新点）

### 3. 系统框图
```
┌──────────┐    ┌──────────┐    ┌──────────┐    ┌──────────┐
│  传感器   │───→│  主控MCU  │───→│  执行器   │───→│  被控对象  │
│  (型号)   │    │  (型号)   │    │  (型号)   │    │          │
└──────────┘    └──────────┘    └──────────┘    └──────────┘
                     │
                ┌──────────┐
                │   电源   │
                │  (方案)  │
                └──────────┘
```
（用 ASCII 框图描述信号流关系，标注关键器件型号）

#### 3.1 电源分配图（必填）
```
电池(XS/XS/XS) ──→ DC-DC1 ──→ 5V ──→ 舵机/传感器
              ──→ DC-DC2 ──→ 3.3V ──→ MCU
              ──→ 电池直出 ──→ 12V ──→ 电机驱动
```
标注每路最大电流和保护措施（保险丝/防反接）。

#### 3.2 通信拓扑（多节点必填）
| 链路 | 协议 | 物理连接 | 波特率/频率 | 帧格式 | 防丢帧机制 |
|------|------|---------|-----------|--------|----------|
| MCU→传感器 | I2C | 杜邦线 | 400kHz | — | CRC |
| 领头车→跟随车 | UART | NRF24L01 | 2Mbps | 0xAA+数据+校验 | 超时重传 |

### 4. 硬件选型

| 类别 | 器件型号 | 数量 | 单价(¥) | 备选型号 | 采购渠道 | 选择理由 |
|------|---------|------|---------|---------|---------|---------|
| 主控芯片 | | | | | | |
| 传感器 | | | | | | |
| 执行器 | | | | | | |
| 电机/舵机驱动 | | | | | | |
| 电源方案 | | | | | | |
| 通信模块 | | | | | | |
| 结构件 | | | | | | |

- **备选型号**：主选器件损坏/缺货时的兼容替代方案，标注性能差异
- **采购渠道**：淘宝/立创商城/得捷等
- **物料总成本**：¥XXX（以实际购买价为准，价格参考 20XX 年 X 月）

### 5. 软件架构

#### 5.1 上下位机任务分配

| MCU | 角色 | 核心任务 | 外设占用 | 运行频率 | 固件规模 |
|------|------|---------|---------|---------|---------|
| MCU_A (型号) | 下位机—运动控制 | 编码器读取、PID速度/位置环、PWM输出 | TIM×2, GPIO×4, UART×1 | PID 1kHz | ~500行 |
| MCU_B (型号) | 上位机—视觉/决策 | 图像采集、目标检测、控制决策、通信中转 | DCMI+DMA, UART×2, SPI×1 | 帧率30fps | ~800行 |

> 若为单MCU方案，说明 RTOS 任务优先级分配和时间片划分。

#### 5.2 主循环与控制流程

```
// ============ 下位机 (MCU_A) main.c 结构 ============
#include "pid.h"
#include "encoder.h"
#include "motor.h"
#include "uart.h"

// 全局状态
typedef enum { IDLE, LINE_FOLLOW, AIMING, FIRING, DONE } SystemState;
SystemState g_state = IDLE;

// 定时器中断 (1kHz) — 硬实时
void TIM2_IRQHandler(void) {
    encoder_read(&left_speed, &right_speed);          // 1. 读编码器
    pid_speed_compute(&left_pid, &right_pid);          // 2. 速度环
    pid_position_compute(&steer_pid, line_error);      // 3. 位置/转向环
    motor_set_pwm(left_output, right_output);          // 4. 输出PWM
}

// 串口接收中断 — 上位机指令解析
void UART1_IRQHandler(void) {
    uint8_t cmd = UART_ReadByte();
    parse_aiming_cmd(cmd, &target_angle, &fire_flag);  // 解析瞄准指令
}

// 主循环 (1ms级, 非实时)
int main(void) {
    HAL_Init();
    encoder_init(); motor_init(); uart_init();
    TIM2_Config_1kHz();

    while(1) {
        switch(g_state) {
        case LINE_FOLLOW:
            // 掉线检测：编码器全零 >200ms → 急停
            if(encoder_stalled() > 200) motor_stop();
            break;
        case AIMING:
            // 收到上位机云台角度 → 即使运动中也持续巡线
            break;
        case FIRING:
            laser_on(); delay_ms(fire_duration); laser_off();
            g_state = LINE_FOLLOW;
            break;
        }
    }
}
```

```
// ============ 上位机 (MCU_B) main.py / main.c 结构 ============
import sensor, image, time
from fpioa_manager import fm
from machine import UART

uart = UART(UART1, 115200)
target_center = (0, 0)

while True:
    img = sensor.snapshot()                          # 1. 采集图像 (30fps)

    # 2. 目标检测 / 颜色阈值二选一
    rects = img.find_rects(threshold=5000)            # 找黑色矩形框
    if rects:
        cx, cy = rects[0].corners_center()
        target_center = (cx, cy)

        # 3. 坐标映射 + PID → 云台角度
        error_yaw = cx - IMG_CENTER_X
        angle = pid_increment(&yaw_pid, 0, error_yaw)

        # 4. 角度 → 串口发送给步进驱动器
        send_stepper_cmd(uart, angle)

        # 5. 瞄准完成判定
        if abs(error_yaw) < AIM_THRESHOLD:
            send_fire_cmd(uart, 0x01)                 # 发开火指令给下位机
```

#### 5.3 通信协议帧格式

| 方向 | 帧头 | 数据 | 校验 | 用途 |
|------|------|------|------|------|
| 上位机→下位机 | 0xAA 0x55 | CMD(1B) + ANGLE(2B) | XOR | 云台角度 + 开火指令 |
| 下位机→上位机 | 0xBB 0x66 | STATE(1B) + SPEED(2B) | XOR | 小车状态 + 当前速度 |

**防丢帧机制**：上位机 100ms 未收到心跳→重发；下位机 500ms 无指令→自动停车。

#### 5.4 状态机设计

```
                 ┌──────────┐
                 │  INIT    │  上电初始化, 舵机归零
                 └────┬─────┘
                      │ 按键启动
                      ▼
         ┌────────────────────────┐
         │    LINE_FOLLOW          │  循迹行驶, 等待瞄准触发
         └───┬───────────────────┬┘
             │ 收到瞄准指令       │ 到达终点
             ▼                    ▼
    ┌─────────────┐        ┌──────────┐
    │   AIMING    │        │  DONE    │ 停车+蜂鸣
    └──┬──────────┘        └──────────┘
       │ 对准完成
       ▼
    ┌─────────────┐
    │   FIRING    │  开火 → 延时 → 关火
    └──┬──────────┘
       │
       ▼ 回到 LINE_FOLLOW
```

#### 5.5 裸机时间片分配（或 RTOS 任务表）

| 任务 | 优先级 | 周期 | 最大执行时间 | 触发方式 |
|------|--------|------|-------------|---------|
| 编码器读取+速度PID | 最高 | 1ms | <100μs | TIM2硬件中断 |
| 灰度/循迹传感器 | 高 | 5ms | <200μs | TIM3中断 |
| 串口指令解析 | 中 | 事件驱动 | <50μs | UART接收中断 |
| 状态机调度 | 低 | 1ms | <500μs | main while(1) |
| 调试输出(OLED) | 最低 | 100ms | <2ms | main空闲 |

#### 5.6 中断优先级设计（NVIC）

多中断同时触发时必须明确抢占关系，否则随机嵌套延迟导致控制失稳。

| 中断源 | 抢占优先级 | 响应优先级 | 硬实时？ | 说明 |
|--------|----------|----------|---------|------|
| 编码器 TIM | 0 | 0 | ✅ 是 | 速度环1kHz，不可延迟 |
| 循迹 ADC DMA | 0 | 1 | ✅ 是 | 传感器数据必须在下一控制周期前就绪 |
| PWM 保护(过流) | 1 | 0 | ✅ 是 | 硬件故障立即响应 |
| UART 接收 | 2 | 0 | ❌ 否 | 可缓冲，但不能丢帧 |
| SysTick | 3 | 0 | ❌ 否 | 1ms系统时钟 |
| 按键外部中断 | 4 | 0 | ❌ 否 | 消抖后处理 |

> **规则**：抢占优先级高的可以打断低的；同抢占级按响应优先级排队。硬实时中断内禁止 printf/浮点/延时。

关键代码骨架：
```c
// NVIC 配置 (MSPM0 SDK)
NVIC_SetPriority(TIMER_0_IRQn,   NVIC_EncodePriority(NVIC_PRIO_GROUP_4, 0, 0));
NVIC_SetPriority(ADC12_IRQn,     NVIC_EncodePriority(NVIC_PRIO_GROUP_4, 0, 1));
NVIC_SetPriority(UART_0_IRQn,    NVIC_EncodePriority(NVIC_PRIO_GROUP_4, 2, 0));
NVIC_SetPriority(SysTick_IRQn,   NVIC_EncodePriority(NVIC_PRIO_GROUP_4, 3, 0));
```

#### 5.7 看门狗 + 错误恢复

电赛 4 天 3 夜无人值守跑飞 = 零分。三层防护：

```
┌─────────────────────────────────────────┐
│ 第1层: 独立看门狗 (IWDG)                  │
│ 超时=500ms, 仅在主循环喂狗               │
│ 中断中绝不喂狗(防止中断活但主循环死)       │
├─────────────────────────────────────────┤
│ 第2层: 任务心跳监控                       │
│ 每个关键任务有一个 last_run_ms 时间戳      │
│ 主循环每 100ms 检查 → 超时则记录+复位     │
├─────────────────────────────────────────┤
│ 第3层: 通信超时降级                       │
│ 上位机200ms无指令 → 回退到纯循迹          │
│ 上位机3s无目标   → 停车等待               │
└─────────────────────────────────────────┘
```

```c
// 看门狗喂狗策略
void main_loop_hook(void) {
    // 仅在所有任务正常时喂狗
    if (task_heartbeat_all_ok()) {
        DL_WWDG_restart(WWDG_INST);  // MSPM0 SDK
    }
    // 任一任务超时 → 不喂狗 → 500ms后自动复位
}

// 复位原因记录(上电后读取, 用于赛后分析)
typedef enum { RST_POWER_ON, RST_WATCHDOG, RST_SOFTWARE, RST_BROWNOUT } ResetCause;
ResetCause g_reset_cause;

void record_reset_cause(void) {
    if (DL_SYSCTL_isResetCauseWWDG()) g_reset_cause = RST_WATCHDOG;
    DL_SYSCTL_clearResetCause();
}
```

#### 5.8 启动自检序列 (POST)

每一行打印 = 一个问题定位时间节省 30 分钟。

```c
// power_on_self_test() — 上电后逐项检查
int power_on_self_test(void) {
    printf("[POST] 开始自检...\r\n");

    // 1. 电源检查
    float vbat = adc_read_voltage(ADC_CH_BAT);
    printf("[POST] 电池电压: %.1fV %s\r\n", vbat, (vbat>7.0)?"OK":"LOW!");

    // 2. I2C 总线扫描 (检测传感器是否在线)
    printf("[POST] I2C扫描: ");
    for (uint8_t addr=1; addr<127; addr++) {
        if (i2c_probe(addr)) printf("0x%02X ", addr);
    }
    printf("\r\n");

    // 3. 编码器回读测试 (电机空转一圈, 检查脉冲数是否正常)
    int pulse_count = encoder_test(MOTOR_LEFT, 100);  // 100ms测试
    printf("[POST] 左编码器脉冲: %d %s\r\n", pulse_count, (pulse_count>10)?"OK":"FAIL");

    // 4. PWM 输出测试 (短暂输出低占空比, 检查电机是否微动)
    motor_test_pwm(MOTOR_LEFT, 5);   // 5%占空比, 0.5s
    printf("[POST] 左电机 PWM: OK\r\n");

    // 5. 通信环回测试
    if (uart_loopback_test()) printf("[POST] UART通信: OK\r\n");
    else                     printf("[POST] UART通信: FAIL!\r\n");

    // 6. OLED 显示测试
    oled_print("POST OK");

    printf("[POST] 自检完成\r\n");
    return POST_ALL_OK;
}
```

#### 5.9 UART 调试控制台 (AT 指令集)

比赛现场改 PID 参数 = 重新编译下载？不。用串口 CLI。

```c
// 调试控制台 — 主循环空闲时处理
void debug_console_poll(void) {
    static char cmd_buf[32];
    if (!uart_gets(cmd_buf, sizeof(cmd_buf))) return;

    // 格式: "命令 参数1 参数2\r\n"
    char cmd[8]; float v1=0, v2=0;
    sscanf(cmd_buf, "%s %f %f", cmd, &v1, &v2);

    if      (strcmp(cmd, "pid")==0 && v1>0) {
        pid_left_speed.Kp = v1;  // pid 2.5  → 实时改Kp
        printf("OK Kp=%.2f\r\n", v1);
    }
    else if (strcmp(cmd, "ki")==0)  { pid_left_speed.Ki = v1; printf("OK\r\n"); }
    else if (strcmp(cmd, "kd")==0)  { pid_left_speed.Kd = v1; printf("OK\r\n"); }
    else if (strcmp(cmd, "sp")==0)  { target_speed = (int16_t)v1; printf("OK\r\n"); }
    else if (strcmp(cmd, "status")==0) {
        printf("spd=%d err=%d pwm=%d stall=%lu\r\n",
               left_speed, line_error, pwm_output, stall_cnt);
    }
    else if (strcmp(cmd, "save")==0)  { flash_save_params(); printf("SAVED\r\n"); }
    else if (strcmp(cmd, "calib")==0) { enter_calibration_mode(); }
    else if (strcmp(cmd, "help")==0)  {
        printf("Commands: pid/ki/kd/sp/status/save/calib/help\r\n");
    }
}
```

#### 5.10 参数持久化 (Flash 模拟 EEPROM)

封箱后上电 = 昨天的 PID 还在。

```c
// MSPM0 Flash 参数存储 (使用末尾 1KB 扇区)
#define FLASH_PARAM_ADDR  0x0001FC00  // MSPM0G3507 Flash末尾1KB
#define PARAM_MAGIC       0xA5A5A5A5  // 校验魔术字

typedef struct {
    uint32_t magic;
    float    pid_kp_speed;
    float    pid_ki_speed;
    float    pid_kd_speed;
    float    pid_kp_line;
    float    pid_kd_line;
    int16_t  target_speed;
    int16_t  target_laps;
    uint32_t crc32;  // 参数完整性校验
} FlashParams;

FlashParams g_params;

void flash_load_params(void) {
    FlashParams *p = (FlashParams*)FLASH_PARAM_ADDR;
    if (p->magic == PARAM_MAGIC && crc32_check(p, sizeof(FlashParams))) {
        memcpy(&g_params, p, sizeof(FlashParams));
    } else {
        flash_load_defaults();  // 首次上电从默认值开始
    }
}

void flash_save_params(void) {
    DL_Flash_eraseSector(FLASH_PARAM_ADDR);  // 擦除1KB扇区
    g_params.magic = PARAM_MAGIC;
    g_params.crc32 = crc32_compute(&g_params, sizeof(FlashParams)-4);
    DL_Flash_programBlock(FLASH_PARAM_ADDR, (uint32_t*)&g_params, sizeof(FlashParams));
}
```

#### 5.11 内存预算表

128KB Flash / 32KB RAM 的环境中，每 KB 都有价值。

| 内存区域 | 用途 | 大小 | 备注 |
|----------|------|------|------|
| .text (Flash) | 代码段 | ~25KB | 含 DriverLib 约8KB |
| .rodata (Flash) | 常量/字库 | ~3KB | OLED字库可选省掉 |
| .data + .bss (RAM) | 全局变量 | ~4KB | PID结构体+状态变量+数组 |
| 栈 (RAM) | 函数调用+局部变量 | ~8KB | 中断嵌套最深时约3KB |
| 堆 (RAM) | malloc动态分配 | 0KB | 电赛代码禁用malloc |
| DMA缓冲区 (RAM) | ADC 灰度数据循环缓冲 | 0.5KB | 双缓冲 ping-pong |
| 通信缓冲区 (RAM) | UART接收FIFO | 1KB | 环形缓冲 |
| **RAM余量** | | **~18.5KB** | 32KB - 已用13.5KB ✅ |

> 规则：RAM余量 < 4KB 时告警；绝对禁止栈溢出（可通过填充模式 `0xDEADBEEF` 事后检查）。

#### 5.12 RTOS 方案模板（单MCU方案选用）

若使用单 MCU 同时处理运动控制+视觉推理：

| 任务 | 优先级 | 栈大小 | 周期 | 核心操作 | 同步机制 |
|------|--------|--------|------|---------|---------|
| `vMotorCtrl` | 5 (最高) | 1KB | 1ms | 编码器读取+PID输出 | 定时器信号量 |
| `vLineDetect` | 4 | 512B | 5ms | 灰度ADC→中线偏差 | 直接变量共享 |
| `vVisionProcess` | 3 | 4KB | 33ms(30fps) | 图像采集+目标检测 | 队列→控制任务 |
| `vCommHandler` | 2 | 512B | 事件驱动 | 串口指令解析 | 消息队列 |
| `vDebugDisplay` | 1 (最低) | 512B | 100ms | OLED刷新+状态上报 | 直接变量共享 |

```c
// FreeRTOS 信号量同步示例
SemaphoreHandle_t xPIDSemaphore;  // 1kHz定时器释放信号量

void TIMER_1KHZ_IRQHandler(void) {
    BaseType_t xHigherPriorityTaskWoken = pdFALSE;
    xSemaphoreGiveFromISR(xPIDSemaphore, &xHigherPriorityTaskWoken);
    portYIELD_FROM_ISR(xHigherPriorityTaskWoken);
}

void vMotorCtrl_Task(void *pvParameters) {
    while(1) {
        xSemaphoreTake(xPIDSemaphore, portMAX_DELAY);  // 等待1ms节拍
        encoder_read(&left, &right);
        motor_set_pwm(pid_compute(&left_pid, target, left),
                      pid_compute(&right_pid, target, right));
    }
}
```

#### 5.13 软件版本分支策略

```
Day2 中午: git tag basic_done     ← 基础功能全部完成, 打标签
Day3:      git checkout -b advanced ← 在分支上开发发挥部分
           若发挥部分搞坏了基础:
             git stash && git checkout basic_done  → 5分钟回退
```

关键备份宏：
```c
// 在发挥部分代码中使用备用入口
#ifdef ADVANCED_MODE
    void draw_circle_on_target();  // 发挥(3) 画圆功能
#else
    void draw_circle_on_target() { return; }  // 空实现, 不影响基础功能
#endif
```

#### 5.14 单元测试桩代码

脱离硬件也能验证算法逻辑正确性。

```c
// test_pid.c — 编译: gcc -DUNIT_TEST test_pid.c pid.c -o test_pid
#ifdef UNIT_TEST
#include <stdio.h>
#include <assert.h>

// 桩函数: 模拟编码器读数
static int16_t mock_encoder = 0;
int16_t encoder_get_speed(uint8_t ch) { return mock_encoder; }

void test_pid_step_response(void) {
    PID pid = {.Kp=2.0, .Ki=0.1, .Kd=0.5};
    float output;

    // 阶跃响应测试: 目标=100, 初始=0
    mock_encoder = 0;
    for (int i=0; i<50; i++) {
        output = pid_compute(&pid, 100, mock_encoder);
        mock_encoder += (int16_t)(output * 0.1);  // 模拟执行器响应
    }
    // 50次迭代后应在目标值 ±5% 内
    assert(mock_encoder > 90 && mock_encoder < 110);
    printf("PASS: PID step response test\r\n");
}

int main(void) {
    test_pid_step_response();
    printf("All tests passed!\r\n");
    return 0;
}
#endif
```

### 6. 算法策略

#### 6.1 控制算法
- 从 `references/algorithm-catalog.md` 选取合适算法
- 控制框图（信号流）
- 关键公式

#### 6.2 信号处理
- 传感器数据预处理方法
- 滤波方案及参数

#### 6.3 关键代码骨架
```c
// PID 增量式实现
float pid_increment(PID *pid, float error) {
    float output = pid->Kp * (error - pid->prev_error)
                 + pid->Ki * error
                 + pid->Kd * (error - 2*pid->prev_error + pid->prev2_error);
    pid->prev2_error = pid->prev_error;
    pid->prev_error = error;
    return output;
}
// 注意：以上是算法骨架，实际实现需根据被控对象特性补全
// - 积分限幅（防饱和）
// - 输出限幅（防超调）
// - 死区处理（防抖动）
```

#### 6.4 参数整定思路
- 参数整定方法
- 预期参数范围
- 现场调试快速调整策略

#### 6.5 代码依赖清单
- 外设驱动：I2C/SPI/UART/DMA
- 算法库：PID/滤波/逆运动学
- 第三方库：OpenCV/OpenMV API
- 开源参考项目 URL

### 6. 关键技术难点与对策

| 难点 | 风险等级 | 对策 |
|------|---------|------|
| | 🔴高/🟡中/🟢低 | |

#### 6.1 整体容灾降级策略
- 哪些模块有降级替代方案（如：视觉识别失败 → 改用红外传感器循迹）
- 降级后的性能损失预估
- 触发降级的判定条件（调试多久无进展后启动降级）

### 7. 参考历年题/方案

| 相关题目 | 借鉴度 | 可借鉴点 |
|----------|--------|---------|
| 20XX-X | ⭐⭐⭐ | |
| 20XX-X | ⭐⭐ | |

### 8. 实现难度评估

| 维度 | 难度 | 锚定描述 |
|------|------|---------|
| 硬件 | ⭐ ~ ⭐⭐⭐ | 焊接复杂度/PCB/结构件数量... |
| 软件 | ⭐ ~ ⭐⭐⭐ | 算法复杂度/预计调试时间... |
| 调试 | ⭐ ~ ⭐⭐⭐ | 现场联调难度/标定流程复杂度... |

> 难度锚定：⭐ = 基于成熟库/模板直接修改，预计 <2h；⭐⭐ = 需要理解原理并自行实现，预计 2-8h；⭐⭐⭐ = 需从零实现复杂算法/多层联调，预计 >8h

#### 8.1 测试验证方案
- 硬件分模块上电测试步骤（电源→MCU最小系统→传感器→执行器）
- 软件单元测试方法（PID单独调试、通信收发测试、传感器数据校验）
- 每个测试的通过标准

### 9. 预估物料成本与时间

- **物料成本**：¥XXX
- **硬件搭建**：X 小时
- **软件开发**：X 小时
- **联合调试**：X 小时

#### 9.1 四天三夜任务分解

| 阶段 | 任务 | 预计耗时 | 里程碑验收标准 |
|------|------|---------|-------------|
| Day1 上午 | 方案确认+物料清点 | 4h | 器件清单核对完毕 |
| Day1 下午 | 硬件搭建（焊接/组装） | 4h | 最小系统上电运行 |
| Day2 | 软件开发+单元测试 | 8h | 各模块独立调通 |
| Day3 | 联调+算法优化 | 8h | 全功能跑通 |
| Day4 上午 | 封装备份+文档撰写 | 4h | 封箱前最终验证 |

### 10. 团队分工建议

| 队员 | 角色 | 硬件阶段 | 软件阶段 | 联调阶段 |
|------|------|---------|---------|---------|
| 队员A | 硬件/结构 | 电路搭建+焊接 | 底层驱动 | 现场调试 |
| 队员B | 软件/算法 | 辅助硬件 | 控制算法+通信 | 参数整定 |
| 队员C | 联调/文档 | 电源+传感器测试 | 上位机/UI | 报告撰写+封箱 |

### 11. 优缺点对比

| 维度 | 优点 | 缺点 |
|------|------|------|
| 可靠性 | | |
| 创新性 | | |
| 实现难度 | | |
| 成本 | | |
| 可扩展性 | | |
| 调试便利性 | | |
| 评分点覆盖 | | |

#### 11.1 评分权重分析
- 本方案重点抢占的评分点
- 各评分项的预期得分区间

---

## 三方案综合对比

| 维度 | 方案A(稳健) | 方案B(创新) | 方案C(折中) |
|------|-----------|-----------|-----------|
| 实现难度 | ⭐ ~ ⭐⭐⭐ | ⭐ ~ ⭐⭐⭐ | ⭐ ~ ⭐⭐⭐ |
| 物料成本 | | | |
| 创新性 | | | |
| 完赛风险 | | | |
| 冲奖概率 | | | |
| 预估得分 | | | |

## 最终推荐

（推荐排序 + 理由 + 注意事项）

---

## 入场第一小时 CheckList

- [ ] 确认题目匹配（对比题目原文与方案的假设条件）
- [ ] 检查器件齐全（按器件表逐一核对，记录缺失项）
- [ ] 分配任务（按团队分工启动）
- [ ] 搭建最小系统验证（MCU下载程序→传感器读数→执行器动作）

## 常见故障排查清单

| 现象 | 可能原因 | 排查步骤 |
|------|---------|---------|
| 上电无反应 | 电源反接/保险丝熔断 | 万用表测输入电压 |
| 电机不转 | 驱动未使能/PWM频率错误 | 示波器测PWM输出 |
| 传感器无数据 | 接线松动/地址冲突 | I2C扫描/逻辑分析仪 |

---

> 方案已保存至 `/tmp/dian-sai-solution-{timestamp}.md`
> 方案是否有用？反馈格式：`反馈：方案X的[部分]需要改进...`
