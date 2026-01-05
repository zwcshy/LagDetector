//
//  LagDetector.m
//  LagDetection
//
//  iOS卡死检测工具 - 主线程监控核心类
//

#import "LagDetector.h"
#import "LagDetectionConfig.h"
#import "LagInfo.h"
#import "LagSystemInfo.h"
#import "LagSystemInfoCollector.h"
#import "LagMainThreadMonitor.h"
#import "LagFPSMonitor.h"
#import "LagStackTraceCollector.h"
#import "LagReporter.h"

@interface LagDetector () <LagMainThreadMonitorDelegate, LagFPSMonitorDelegate>

// 注意：config 和 delegate 已在主接口中声明，这里不需要重复声明
// isEnabled 在主接口中声明为 readonly，这里可以重新声明为 readwrite（如果需要）
@property (nonatomic, readwrite) BOOL isEnabled;

// 私有属性
@property (nonatomic, strong) LagMainThreadMonitor *mainThreadMonitor;
@property (nonatomic, strong) LagFPSMonitor *lagFPSMonitor;
@property (nonatomic, strong) LagStackTraceCollector *stackTraceCollector;
@property (nonatomic, strong) LagReporter *reporter;

@end

@implementation LagDetector

+ (instancetype)shared {
    static LagDetector *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[LagDetector alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _config = [LagDetectionConfig defaultConfig];
        [self setupComponents];
    }
    return self;
}

- (void)start {
    if (self.isEnabled) {
        NSLog(@"⚠️ LagDetector: 已经启动，无需重复启动");
        return;
    }
    
    self.isEnabled = YES;
    
    // 启动各个组件
    [self.mainThreadMonitor start];
    [self.lagFPSMonitor start];
    [self.stackTraceCollector start];
    
    NSLog(@"✅ LagDetector: 已启动");
}

- (void)stop {
    if (!self.isEnabled) {
        return;
    }
    
    self.isEnabled = NO;
    
    // 停止各个组件
    [self.mainThreadMonitor stop];
    [self.lagFPSMonitor stop];
    [self.stackTraceCollector stop];
    
    NSLog(@"✅ LagDetector: 已停止");
}

- (void)updateConfig:(LagDetectionConfig *)config {
    self.config = config;
    [self setupComponents];
    
    if (self.isEnabled) {
        [self stop];
        [self start];
    }
}

- (void)triggerDetection {
    if (!self.isEnabled) {
        NSLog(@"⚠️ LagDetector: 未启动，无法触发检测");
        return;
    }
    
    [self.mainThreadMonitor checkMainThread];
}

- (LagReporter *)getReporter {
    return self.reporter;
}

#pragma mark - Private Methods

- (void)setupComponents {
    // 创建主线程监控器
    self.mainThreadMonitor = [[LagMainThreadMonitor alloc] initWithConfig:self.config
                                                                 delegate:self];
    
    // 创建FPS监控器
    self.lagFPSMonitor = [[LagFPSMonitor alloc] initWithConfig:self.config
                                                      delegate:self];
    
    // 创建堆栈追踪收集器
    self.stackTraceCollector = [[LagStackTraceCollector alloc] initWithConfig:self.config];
    
    // 创建报告器
    self.reporter = [[LagReporter alloc] initWithConfig:self.config];
}

#pragma mark - LagMainThreadMonitorDelegate

- (void)mainThreadMonitor:(LagMainThreadMonitor *)monitor didDetectBlock:(NSTimeInterval)duration {
    [self handleMainThreadBlock:duration withStackSnapshot:nil];
}

- (void)mainThreadMonitor:(LagMainThreadMonitor *)monitor didDetectBlock:(NSTimeInterval)duration withStackSnapshot:(NSArray<NSString *> *)stackSnapshot {
    [self handleMainThreadBlock:duration withStackSnapshot:stackSnapshot];
}

#pragma mark - LagFPSMonitorDelegate

- (void)fpsMonitor:(LagFPSMonitor *)monitor didDetectLowFPS:(double)fps {
    [self handleLowFPS:fps];
}

#pragma mark - Internal Methods

- (void)handleMainThreadBlock:(NSTimeInterval)duration {
    [self handleMainThreadBlock:duration withStackSnapshot:nil];
}

- (void)handleMainThreadBlock:(NSTimeInterval)duration withStackSnapshot:(NSArray<NSString *> *)stackSnapshot {
    if (!self.isEnabled) {
        return;
    }
    
    // 优先使用从主线程监控器传递过来的堆栈快照（使用 Mach API 收集的）
    NSArray<NSString *> *stackTraces = nil;
    if (stackSnapshot && stackSnapshot.count > 0) {
        // 使用传递过来的堆栈快照（已经是格式化好的）
        stackTraces = stackSnapshot;
    } else {
        // 备选方案：尝试收集主线程堆栈
        stackTraces = [self.stackTraceCollector collectMainThreadStackTraces];
    }
    
    // 获取当前FPS
    double currentFPS = self.lagFPSMonitor.currentFPS;
    
    // 获取系统信息
    LagSystemInfo *systemInfo = [LagSystemInfoCollector collect];
    
    // 创建卡死信息
    LagInfo *lagInfo = [[LagInfo alloc] initWithDuration:duration
                                               timestamp:[NSDate date]
                                             stackTraces:stackTraces
                                              currentFPS:currentFPS
                                              systemInfo:systemInfo];
    
    // 通知代理
    if ([self.delegate respondsToSelector:@selector(lagDetector:didDetectLag:)]) {
        [self.delegate lagDetector:self didDetectLag:lagInfo];
    }
    
    // 记录报告
    [self.reporter reportLagInfo:lagInfo];
}

- (void)handleLowFPS:(double)fps {
    if (!self.isEnabled) {
        return;
    }
    
    if ([self.delegate respondsToSelector:@selector(lagDetector:didDetectLowFPS:)]) {
        [self.delegate lagDetector:self didDetectLowFPS:fps];
    }
}

@end

