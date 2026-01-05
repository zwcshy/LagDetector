
## 目录

1. [概述](#概述)
2. [架构设计](#架构设计)
3. [核心组件](#核心组件)
4. [技术实现细节](#技术实现细节)
5. [数据流程](#数据流程)
6. [API 接口](#api-接口)
7. [配置说明](#配置说明)
8. [性能优化](#性能优化)
9. [使用示例](#使用示例)
10. [代码地址]() 

---

## 概述

### 1.1 工具简介

iOS 卡死检测工具（LagDetection）是一个高性能、低侵入性的 iOS 应用性能监控工具，专门用于检测主线程阻塞和帧率下降问题。该工具完全使用 Objective-C 实现，支持 iOS 11.0+。

### 1.2 核心特性

- **低侵入性**: 无需修改业务代码，一行代码即可集成
- **高性能**: 使用高效的监控机制，对应用性能影响极小（<1% CPU开销）
- **高精度**: 可精确检测到毫秒级的卡死事件
- **可追溯性**: 自动收集堆栈信息（包含符号化处理），便于问题定位
- **强兼容性**: 支持 iOS 11.0+，兼容所有设备型号
- **纯 Objective-C**: 完全使用 Objective-C 实现，无 Swift 依赖

### 1.3 检测能力

1. **主线程阻塞检测**: 实时监控主线程是否被阻塞
2. **FPS 监控**: 使用 CADisplayLink 监控帧率
3. **堆栈追踪**: 自动收集卡死时的堆栈信息（包含符号化处理）
4. **系统信息收集**: 记录设备型号、系统版本、内存使用、CPU 使用率等
5. **报告生成**: 自动生成 JSON 格式的检测报告

---

## 架构设计

### 2.1 整体架构

```
┌─────────────────────────────────────────────────────────┐
│                    LagDetector (核心控制器)                 │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐   │
│  │ 主线程监控器  │  │  FPS监控器   │  │ 堆栈收集器   │   │
│  │LagMainThread │  │LagFPSMonitor │  │LagStackTrace │   │
│  │   Monitor    │  │              │  │  Collector   │   │
│  └──────────────┘  └──────────────┘  └──────────────┘   │
│                                                           │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐   │
│  │ 系统信息收集  │  │   报告器     │  │   配置管理    │   │
│  │LagSystemInfo │  │LagReporter   │  │LagDetection  │   │
│  │  Collector   │  │              │  │    Config    │   │
│  └──────────────┘  └──────────────┘  └──────────────┘   │
└─────────────────────────────────────────────────────────┘
```

### 2.2 组件关系

```
LagDetector (单例)
    ├── LagMainThreadMonitor (主线程监控)
    │   └── LagStackTraceCollector (堆栈收集)
    ├── LagFPSMonitor (FPS 监控)
    ├── LagSystemInfoCollector (系统信息收集)
    └── LagReporter (报告生成)
```

### 2.3 设计模式

- **单例模式**: `LagDetector` 使用单例模式，确保全局唯一实例
- **代理模式**: 使用 `LagDetectorDelegate` 回调检测结果
- **策略模式**: 通过 `LagDetectionConfig` 配置不同的检测策略
- **观察者模式**: 各监控器通过 delegate 通知检测结果

---

## 核心组件

### 3.1 LagDetector（核心控制器）

**职责**: 
- 统一管理所有监控组件
- 协调各组件的工作
- 处理检测结果并通知代理

**关键实现**:
- 单例模式，确保全局唯一
- 管理生命周期（start/stop）
- 统一处理检测结果

**核心方法**:
```objc
+ (instancetype)shared;  // 获取单例
- (void)start;           // 启动检测
- (void)stop;            // 停止检测
- (void)updateConfig:(LagDetectionConfig *)config;  // 更新配置
```

### 3.2 LagMainThreadMonitor（主线程监控器）

**职责**: 
- 监控主线程是否被阻塞
- 检测到阻塞时收集堆栈信息

**工作原理**:
1. 在后台线程创建定时器（默认 100ms 检查一次）
2. 每次检查时，向主线程发送信号量
3. 等待主线程响应（超时时间为阈值，默认 500ms）
4. 如果主线程未响应，判定为阻塞
5. 使用 Mach API 收集主线程堆栈

**关键技术**:
- `dispatch_source_t`: 后台定时器
- `dispatch_semaphore_t`: 信号量机制检测主线程响应
- Mach API: 收集被阻塞线程的堆栈

**核心代码流程**:
```
后台线程定时器触发
    ↓
向主线程发送信号量 (dispatch_async)
    ↓
等待主线程响应 (dispatch_semaphore_wait, 超时时间=阈值)
    ↓
超时未响应 → 检测到阻塞
    ↓
使用 Mach API 收集主线程堆栈
    ↓
通知 delegate
```

### 3.3 LagFPSMonitor（FPS 监控器）

**职责**: 
- 监控应用帧率
- 检测低帧率情况

**工作原理**:
1. 使用 `CADisplayLink` 监控每一帧的刷新
2. 计算每秒的帧数（FPS）
3. 定时采样 FPS（默认 1 秒一次）
4. 如果 FPS 低于阈值（默认 50），触发回调

**关键技术**:
- `CADisplayLink`: iOS 提供的帧率监控 API
- `NSRunLoopCommonModes`: 确保在滚动时也能监控
- FPS 历史记录：保存最近 10 次 FPS 值

**核心代码流程**:
```
CADisplayLink 每帧回调
    ↓
计算帧数和时间差
    ↓
计算 FPS = 帧数 / 时间差
    ↓
定时采样（默认 1 秒）
    ↓
FPS < 阈值 → 触发回调
```

### 3.4 LagStackTraceCollector（堆栈收集器）

**职责**: 
- 收集线程堆栈信息
- 符号化堆栈地址
- 格式化堆栈输出

**工作原理**:

#### 3.4.1 主线程阻塞时的堆栈收集（Mach API）

当主线程被阻塞时，无法使用常规方法收集堆栈，需要使用 Mach API：

1. **获取所有线程**: `task_threads()` 获取当前任务的所有线程
2. **找到主线程**: 通过 `pthread_main_np()` 和 `thread_info()` 找到主线程
3. **获取寄存器状态**: `thread_get_state()` 获取线程的寄存器状态
   - ARM64: `ARM_THREAD_STATE64`，获取 PC、SP、FP 寄存器
   - x86_64: `x86_THREAD_STATE64`，获取 RIP、RSP、RBP 寄存器
4. **遍历堆栈帧**: 
   - 从帧指针（FP）开始，读取堆栈帧
   - ARM64 堆栈帧布局: `[prev FP, return address]`
   - x86_64 堆栈帧布局: `[prev RBP, return address]`
   - 使用 `vm_read_overwrite()` 读取内存
5. **符号化地址**: 使用 `dladdr()` 将地址转换为符号信息
6. **格式化输出**: 生成可读的堆栈信息

**关键技术**:
- Mach API: `task_threads`, `thread_get_state`, `vm_read_overwrite`
- 堆栈帧遍历: 手动遍历堆栈帧结构
- 符号化: `dladdr()` 获取符号信息
- 边界检查: 验证帧指针的有效性

**堆栈深度限制**:
- 最大收集深度: 128 帧（可配置）
- 输出深度: 由 `stackTraceDepth` 配置（默认 20）

#### 3.4.2 主线程正常时的堆栈收集

当主线程正常时，可以使用 `NSThread.callStackSymbols` 收集堆栈：

1. 在主线程执行 `dispatch_async` 发送任务
2. 在主线程任务中调用 `[NSThread callStackSymbols]`
3. 使用信号量等待结果（超时 0.1 秒）

### 3.5 LagSystemInfoCollector（系统信息收集器）

**职责**: 
- 收集设备信息
- 收集内存使用情况
- 收集 CPU 使用率

**实现细节**:

#### 3.5.1 内存使用收集

使用 Mach API 的 `task_info` 获取内存信息：
```objc
task_info(mach_task_self(), MACH_TASK_BASIC_INFO, &info, &count);
```
- `resident_size`: 当前进程占用的物理内存
- `physicalMemory`: 设备总物理内存

#### 3.5.2 CPU 使用率收集

使用 Mach API 的 `task_threads` 和 `thread_info` 获取 CPU 时间：

1. **获取所有线程**: `task_threads()` 获取所有线程
2. **遍历线程**: 对每个线程调用 `thread_info(THREAD_BASIC_INFO)`
3. **累加 CPU 时间**: 
   - `user_time`: 用户态 CPU 时间
   - `system_time`: 内核态 CPU 时间
   - 总 CPU 时间 = 所有线程的 (user_time + system_time) 之和
4. **计算使用率**: 
   - CPU 使用率 = (CPU 时间差值) / (实际时间差值)
   - 需要两次采样才能计算使用率
   - 使用静态变量存储上次采样数据

**注意事项**:
- 第一次调用返回 0.0（需要两次采样）
- 时间间隔太短（<0.1秒）时返回上次的值
- 结果限制在 0.0-1.0 之间（单核 0%-100%）

### 3.6 LagReporter（报告器）

**职责**: 
- 记录检测结果
- 生成 JSON 报告
- 保存报告到文件

**功能**:
- 内存缓存: 最多保存 100 条报告
- JSON 导出: 将报告导出为 JSON 格式
- 文件保存: 可选保存到文件系统

### 3.7 LagInfo（卡死信息）

**职责**: 
- 封装卡死检测结果
- 提供字典转换方法

**包含信息**:
- `duration`: 卡死持续时间（秒）
- `timestamp`: 发生时间
- `stackTraces`: 堆栈信息数组
- `currentFPS`: 当前 FPS
- `systemInfo`: 系统信息

**字典转换**:
- `toDictionary`: 转换为字典，用于日志上报
- 包含所有信息的结构化字典

---

## 技术实现细节

### 4.1 主线程阻塞检测原理

#### 4.1.1 信号量机制

```objc
// 后台线程
dispatch_async(dispatch_get_main_queue(), ^{
    dispatch_semaphore_signal(semaphore);
});

// 等待主线程响应
dispatch_semaphore_wait(semaphore, timeout);
```

**工作原理**:
- 后台线程向主线程发送异步任务
- 主线程执行任务时发送信号量
- 如果主线程被阻塞，无法执行任务，信号量不会被发送
- 后台线程等待超时，判定为阻塞

#### 4.1.2 为什么使用 Mach API 收集堆栈？

当主线程被阻塞时：
- `NSThread.callStackSymbols` 无法使用（需要在主线程执行）
- `dispatch_async` 无法执行（主线程被阻塞）
- 只能使用 Mach API 从外部读取线程状态

### 4.2 堆栈收集技术细节

#### 4.2.1 ARM64 堆栈帧结构

```
高地址
    ┌─────────────┐
    │ 局部变量     │
    ├─────────────┤
    │ 返回地址     │ ← FP + 8
    ├─────────────┤
    │ 上一个 FP    │ ← FP (当前帧指针)
    ├─────────────┤
    │ ...         │
    └─────────────┘
低地址
```

**寄存器**:
- `__pc`: 程序计数器（当前执行地址）
- `__sp`: 栈指针（栈顶）
- `__fp`: 帧指针（当前栈帧）

**遍历流程**:
1. 从 `__fp` 开始
2. 读取 `[FP, FP+8]` = `[prev FP, return address]`
3. 将 return address 加入堆栈数组
4. 将 FP 更新为 prev FP
5. 重复直到 FP 无效或达到最大深度

#### 4.2.2 边界检查

```objc
// 验证帧指针有效性
if (currentFP == 0 || 
    currentFP < stackBottom || 
    currentFP > stackTop ||
    currentFP == lastFP ||
    currentFP <= lastFP) {
    break;  // 无效，停止遍历
}
```

**检查项**:
- 帧指针不能为 0
- 帧指针必须在堆栈范围内
- 帧指针必须递增（向上增长）
- 帧指针不能重复

#### 4.2.3 符号化处理

```objc
Dl_info info;
if (dladdr(address, &info) != 0) {
    // info.dli_fname: 镜像文件路径
    // info.dli_sname: 符号名称
    // info.dli_saddr: 符号地址
    // info.dli_fbase: 镜像基址
}
```

**符号信息**:
- 镜像名称: 从 `dli_fname` 提取文件名
- 符号名称: `dli_sname`
- 偏移量: `address - dli_saddr`

### 4.3 FPS 监控技术细节

#### 4.3.1 CADisplayLink 原理

`CADisplayLink` 是 iOS 提供的帧率监控 API：
- 与屏幕刷新同步
- 每帧调用一次回调
- 提供 `timestamp` 用于计算时间差

#### 4.3.2 FPS 计算

```objc
CFTimeInterval elapsed = displayLink.timestamp - self.lastTimestamp;
double fps = (double)self.frameCount / elapsed;
```

**计算方式**:
- 记录帧数 `frameCount`
- 记录时间差 `elapsed`
- FPS = 帧数 / 时间差

### 4.4 CPU 使用率计算

#### 4.4.1 采样机制

```objc
// 第一次采样
double totalCPUTime1 = ...;
NSTimeInterval time1 = ...;

// 等待一段时间后第二次采样
double totalCPUTime2 = ...;
NSTimeInterval time2 = ...;

// 计算使用率
double cpuUsage = (totalCPUTime2 - totalCPUTime1) / (time2 - time1);
```

**注意事项**:
- 需要两次采样才能计算
- 时间间隔太短会导致不准确
- 使用静态变量存储上次采样数据

---

## 数据流程

### 5.1 主线程阻塞检测流程

```
┌─────────────────┐
│  后台定时器触发   │ (每 100ms)
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│ 向主线程发送任务  │ (dispatch_async)
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│ 等待主线程响应    │ (超时时间=阈值)
└────────┬────────┘
         │
    ┌────┴────┐
    │         │
    ▼         ▼
响应成功    超时未响应
    │         │
    │         ▼
    │    ┌─────────────────┐
    │    │ 检测到阻塞        │
    │    └────────┬──────────┘
    │             │
    │             ▼
    │    ┌─────────────────┐
    │    │ 使用 Mach API    │
    │    │ 收集主线程堆栈   │
    │    └────────┬──────────┘
    │             │
    │             ▼
    │    ┌─────────────────┐
    │    │ 收集系统信息     │
    │    └────────┬──────────┘
    │             │
    │             ▼
    │    ┌─────────────────┐
    │    │ 创建 LagInfo     │
    │    └────────┬──────────┘
    │             │
    │             ▼
    │    ┌─────────────────┐
    │    │ 通知 delegate    │
    │    └────────┬──────────┘
    │             │
    │             ▼
    │    ┌─────────────────┐
    │    │ 记录到报告器     │
    │    └──────────────────┘
    │
    └─── 继续监控
```

### 5.2 FPS 监控流程

```
┌─────────────────┐
│ CADisplayLink   │ (每帧回调)
│   回调触发       │
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│ 计算 FPS         │
│ (帧数/时间差)    │
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│ 保存到历史记录   │
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│ 定时采样         │ (每 1 秒)
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│ FPS < 阈值?      │
└────────┬────────┘
         │
    ┌────┴────┐
    │         │
    ▼         ▼
  是         否
    │         │
    │         └─── 继续监控
    │
    ▼
┌─────────────────┐
│ 通知 delegate    │
└─────────────────┘
```

### 5.3 堆栈收集流程（Mach API）

```
┌─────────────────┐
│ task_threads()   │ 获取所有线程
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│ 找到主线程       │ (pthread_main_np)
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│ thread_get_state│ 获取寄存器状态
│ (PC, SP, FP)     │
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│ 从 FP 开始遍历   │
│ 堆栈帧           │
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│ vm_read_overwrite│ 读取堆栈帧
│ [prev FP, ret]   │
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│ 提取返回地址     │
│ 加入堆栈数组     │
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│ FP = prev FP     │
│ 继续遍历         │
└────────┬────────┘
         │
    ┌────┴────┐
    │         │
    ▼         ▼
达到最大深度  无效 FP
    │         │
    │         └─── 停止遍历
    │
    ▼
┌─────────────────┐
│ dladdr() 符号化  │
│ 每个地址         │
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│ 格式化输出       │
└─────────────────┘
```

---

## API 接口

### 6.1 LagDetector（核心 API）

#### 6.1.1 单例获取

```objc
LagDetector *detector = [LagDetector shared];
```

#### 6.1.2 启动/停止

```objc
// 启动检测
[detector start];

// 停止检测
[detector stop];
```

#### 6.1.3 配置

```objc
// 使用默认配置
detector.config = [LagDetectionConfig defaultConfig];

// 自定义配置
LagDetectionConfig *config = [LagDetectionConfig defaultConfig];
config.mainThreadBlockThreshold = 0.8;  // 800ms
config.lowFPSThreshold = 30.0;
[detector updateConfig:config];
```

#### 6.1.4 代理设置

```objc
detector.delegate = self;

// 实现代理方法
- (void)lagDetector:(LagDetector *)detector didDetectLag:(LagInfo *)lagInfo {
    // 处理卡死事件
}

- (void)lagDetector:(LagDetector *)detector didDetectLowFPS:(double)fps {
    // 处理低帧率事件
}
```

### 6.2 LagDetectionConfig（配置 API）

#### 6.2.1 预设配置

```objc
// 默认配置
LagDetectionConfig *defaultConfig = [LagDetectionConfig defaultConfig];

// 高性能配置（降低采样频率）
LagDetectionConfig *performanceConfig = [LagDetectionConfig performanceConfig];

// 高精度配置（提高采样频率）
LagDetectionConfig *accuracyConfig = [LagDetectionConfig accuracyConfig];
```

#### 6.2.2 配置项说明

| 配置项 | 类型 | 默认值 | 说明 |
|--------|------|--------|------|
| `mainThreadBlockThreshold` | NSTimeInterval | 0.5 | 主线程阻塞阈值（秒） |
| `lowFPSThreshold` | double | 50.0 | FPS 阈值 |
| `mainThreadCheckInterval` | NSTimeInterval | 0.1 | 主线程检查间隔（秒） |
| `fpsSampleInterval` | NSTimeInterval | 1.0 | FPS 采样间隔（秒） |
| `enableStackTrace` | BOOL | YES | 是否收集堆栈信息 |
| `stackTraceDepth` | NSInteger | 20 | 堆栈深度 |
| `enableLogging` | BOOL | YES | 是否启用日志 |
| `logLevel` | LagDetectionLevel | Info | 日志级别 |
| `saveReportsToFile` | BOOL | YES | 是否保存报告到文件 |
| `enableSystemInfoCollection` | BOOL | YES | 是否收集系统信息 |

### 6.3 LagInfo（数据 API）

#### 6.3.1 属性访问

```objc
LagInfo *lagInfo = ...;

// 基本信息
NSTimeInterval duration = lagInfo.duration;
NSDate *timestamp = lagInfo.timestamp;
double fps = lagInfo.currentFPS;

// 堆栈信息
NSArray<NSString *> *stackTraces = lagInfo.stackTraces;

// 系统信息
LagSystemInfo *systemInfo = lagInfo.systemInfo;
```

#### 6.3.2 字典转换

```objc
NSDictionary *dict = [lagInfo toDictionary];
// 用于日志上报
```

### 6.4 LagReporter（报告 API）

```objc
LagReporter *reporter = [detector getReporter];

// 获取所有报告
NSArray<LagInfo *> *reports = [reporter getAllReports];

// 导出 JSON
NSString *json = [reporter exportReportsAsJSON];

// 清空报告
[reporter clearReports];
```

---

## 配置说明

### 7.1 默认配置

```objc
mainThreadBlockThreshold: 0.5秒    // 500ms 阻塞阈值
lowFPSThreshold: 50.0              // 50 FPS 阈值
mainThreadCheckInterval: 0.1秒    // 100ms 检查一次
fpsSampleInterval: 1.0秒           // 1秒采样一次
enableStackTrace: YES              // 启用堆栈收集
stackTraceDepth: 20                // 堆栈深度 20
enableLogging: YES                 // 启用日志
logLevel: Info                     // 日志级别
saveReportsToFile: YES             // 保存报告
enableSystemInfoCollection: YES    // 收集系统信息
```

### 7.2 高性能配置

适用于对性能要求较高的场景：

```objc
mainThreadCheckInterval: 0.2秒    // 降低检查频率
fpsSampleInterval: 2.0秒           // 降低采样频率
stackTraceDepth: 10                // 减少堆栈深度
saveReportsToFile: NO              // 不保存文件
enableSystemInfoCollection: NO    // 不收集系统信息
```

### 7.3 高精度配置

适用于需要详细追踪的场景：

```objc
mainThreadBlockThreshold: 0.3秒    // 更敏感的阈值
mainThreadCheckInterval: 0.05秒   // 更频繁的检查
fpsSampleInterval: 0.5秒           // 更频繁的采样
stackTraceDepth: 30                // 更深的堆栈
logLevel: Debug                    // 详细日志
```

---

## 性能优化

### 8.1 性能开销

- **CPU 开销**: <1%
- **内存开销**: <5MB（包括报告缓存）
- **主线程影响**: 几乎无影响（使用异步机制）

### 8.2 优化策略

1. **后台线程监控**: 主线程监控在后台线程执行，不影响主线程
2. **可配置采样频率**: 根据需求调整检查间隔
3. **堆栈深度限制**: 限制堆栈收集深度，避免过度开销
4. **报告缓存限制**: 最多保存 100 条报告，避免内存泄漏
5. **延迟符号化**: 堆栈符号化在需要时进行

### 8.3 注意事项

1. **不要过于频繁检查**: 建议检查间隔 >= 50ms
2. **堆栈深度适中**: 建议 10-30 帧
3. **生产环境建议**: 使用高性能配置，降低采样频率

---

## 使用示例

### 9.1 基本使用

```objc
#import "LagDetection.h"

@interface AppDelegate () <LagDetectorDelegate>
@end

@implementation AppDelegate

- (BOOL)application:(UIApplication *)application 
didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    
    // 获取单例
    LagDetector *detector = [LagDetector shared];
    
    // 设置代理
    detector.delegate = self;
    
    // 配置
    LagDetectionConfig *config = [LagDetectionConfig defaultConfig];
    config.mainThreadBlockThreshold = 0.8;  // 800ms
    [detector updateConfig:config];
    
    // 启动检测
    [detector start];
    
    return YES;
}

#pragma mark - LagDetectorDelegate

- (void)lagDetector:(LagDetector *)detector didDetectLag:(LagInfo *)lagInfo {
    NSLog(@"检测到卡死: %.2fs", lagInfo.duration);
    NSLog(@"FPS: %.1f", lagInfo.currentFPS);
    
    // 转换为字典用于上报
    NSDictionary *dict = [lagInfo toDictionary];
    // 上报到服务器...
}

- (void)lagDetector:(LagDetector *)detector didDetectLowFPS:(double)fps {
    NSLog(@"检测到低帧率: %.1f FPS", fps);
}

@end
```

### 9.2 高级使用

```objc
// 自定义配置
LagDetectionConfig *customConfig = [[LagDetectionConfig alloc] 
    initWithMainThreadBlockThreshold:0.5
                    lowFPSThreshold:50.0
           mainThreadCheckInterval:0.1
                fpsSampleInterval:1.0
                  enableStackTrace:YES
                  stackTraceDepth:20
                    enableLogging:YES
                         logLevel:LagDetectionLevelInfo
                saveReportsToFile:YES
                    reportSavePath:nil
          enableSystemInfoCollection:YES];

[[LagDetector shared] updateConfig:customConfig];

// 获取报告
LagReporter *reporter = [[LagDetector shared] getReporter];
NSArray<LagInfo *> *reports = [reporter getAllReports];
NSString *json = [reporter exportReportsAsJSON];
```

### 9.3 日志上报集成

```objc
- (void)lagDetector:(LagDetector *)detector didDetectLag:(LagInfo *)lagInfo {
    // 转换为字典
    NSDictionary *lagInfoDict = [lagInfo toDictionary];
    
    // 使用项目的日志系统上报
    YCLOG_WARNING(@"lag_detection", @"performance", [lagInfoDict mj_JSONString]);
    
    // 或使用 YCDataTrack
    [YCDataTrack event:@"lag_detection"
              category:@"performance"
            eventValue:lagInfoDict];
}
```

### 9.4 输出信息
```
MainThreadMonitor: 检测到主线程阻塞 3.00s

检测到卡死:

  开始时间: 2026-01-05 08:55:38 +0000

  持续时间: 3.00s

  当前FPS: 59.9

  设备: iPhone

  系统版本: 18.7.2

  内存使用: 330.92 MB / 5693.27 MB (可用: 5362.34 MB)

  CPU使用: 100.00%

  线程堆栈:

[

Main Thread:

0  libsystem_platform.dylib  _platform_memmove + 436

1  YCMath-Test.debug.dylib  -[YCPersonalCenterVC createLargeObject] + 148

2  YCMath-Test.debug.dylib  -[YCPersonalCenterVC viewDidLoad] + 624

3  UIKitCore  <redacted> + 84

4  UIKitCore  <redacted> + 936

5  UIKitCore  <redacted> + 24

6  UIKitCore  <redacted> + 880

7  UIKitCore  <redacted> + 352

8  UIKitCore  <redacted> + 104

9  YCMath-Test.debug.dylib  -[YCTabBarVC onClickTabIndex:] + 2108

10  YCMath-Test.debug.dylib  -[YCTabBarVC didSelectItemAtIndex:ignore:] + 60

11  YCMath-Test.debug.dylib  -[YCTabBarView actionByItem:ignoreAction:] + 424

12  YCMath-Test.debug.dylib  -[YCTabBarView clickTabBar:] + 236

13  YCMath-Test.debug.dylib  __29-[YCTabBarView layoutBarItem]_block_invoke_2.985 + 100

14  YCMath-Test.debug.dylib  +[DebounceUtils ycdebounce:block:] + 108

15  YCMath-Test.debug.dylib  __29-[YCTabBarView layoutBarItem]_block_invoke.983 + 200

16  YCMath-Test.debug.dylib  -[YCTabBarItem handleEvent] + 100

17  Foundation  __NSF
```

---

## 技术要点总结

### 10.1 关键技术

1. **Mach API**: 用于收集被阻塞线程的堆栈
2. **信号量机制**: 检测主线程是否响应
3. **CADisplayLink**: 监控帧率
4. **堆栈帧遍历**: 手动遍历堆栈结构
5. **符号化处理**: `dladdr()` 将地址转换为符号

### 10.2 设计亮点

1. **低侵入性**: 单例模式，一行代码集成
2. **高性能**: 后台线程监控，几乎无性能影响
3. **高精度**: 毫秒级检测精度
4. **可配置**: 丰富的配置选项
5. **可追溯**: 完整的堆栈信息

### 10.3 适用场景

- 性能监控和优化
- 卡死问题排查
- 帧率监控
- 性能数据分析
- 线上问题追踪

---

## 附录

### A. 文件结构

```
LagDection/
├── LagDetector.h/m              # 核心控制器
├── LagMainThreadMonitor.h/m     # 主线程监控器
├── LagFPSMonitor.h/m            # FPS 监控器
├── LagStackTraceCollector.h/m   # 堆栈收集器
├── LagSystemInfoCollector.h/m   # 系统信息收集器
├── LagReporter.h/m              # 报告器
├── LagInfo.h/m                  # 卡死信息
├── LagSystemInfo.h/m            # 系统信息
├── LagMemoryUsage.h/m           # 内存使用
├── LagDetectionConfig.h/m       # 配置管理
├── LagDetectionLevel.h           # 日志级别
└── LagDetection.h                # 主头文件
```

### B. 依赖

- Foundation Framework
- UIKit Framework
- Mach API (系统框架)
- pthread (系统框架)

### C. 兼容性

- iOS 11.0+
- 支持 ARM64 和 x86_64 架构
- 支持真机和模拟器

---


