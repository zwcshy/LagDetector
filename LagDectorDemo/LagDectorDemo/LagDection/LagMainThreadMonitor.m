//
//  LagMainThreadMonitor.m
//  LagDetection
//
//  主线程监控器 - 低侵入性实现
//

#import "LagMainThreadMonitor.h"
#import "LagDetectionConfig.h"
#import "LagDetectionLevel.h"
#import "LagStackTraceCollector.h"

@interface LagMainThreadMonitor ()

@property (nonatomic, strong) LagDetectionConfig *config;
@property (nonatomic, weak) id<LagMainThreadMonitorDelegate> delegate;
@property (nonatomic, strong) dispatch_source_t checkTimer;
@property (nonatomic, strong) NSDate *lastResponseTime;
@property (nonatomic, assign) BOOL isMonitoring;
@property (nonatomic, strong) dispatch_semaphore_t semaphore;
@property (nonatomic, strong) LagStackTraceCollector *stackTraceCollector;
@property (nonatomic, strong) NSMutableArray<NSString *> *mainThreadStackSnapshot;

@end

@implementation LagMainThreadMonitor

- (instancetype)initWithConfig:(LagDetectionConfig *)config
                      delegate:(id<LagMainThreadMonitorDelegate>)delegate {
    self = [super init];
    if (self) {
        _config = config;
        _delegate = delegate;
        _semaphore = dispatch_semaphore_create(0);
        _lastResponseTime = [NSDate date];
        _stackTraceCollector = [[LagStackTraceCollector alloc] initWithConfig:config];
        _mainThreadStackSnapshot = [NSMutableArray array];
    }
    return self;
}

- (void)start {
    if (self.isMonitoring) {
        return;
    }
    
    self.isMonitoring = YES;
    self.lastResponseTime = [NSDate date];
    
    // 创建定时器，在后台线程运行
    dispatch_queue_t queue = dispatch_queue_create("com.lagdetection.mainthread.monitor", DISPATCH_QUEUE_SERIAL);
    self.checkTimer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, queue);
    
    dispatch_source_set_timer(self.checkTimer,
                              DISPATCH_TIME_NOW,
                              (int64_t)(self.config.mainThreadCheckInterval * NSEC_PER_SEC),
                              (int64_t)(self.config.mainThreadCheckInterval * NSEC_PER_SEC));
    
    __weak typeof(self) weakSelf = self;
    dispatch_source_set_event_handler(self.checkTimer, ^{
        [weakSelf checkMainThread];
    });
    
    dispatch_resume(self.checkTimer);
}

- (void)stop {
    if (!self.isMonitoring) {
        return;
    }
    
    self.isMonitoring = NO;
    if (self.checkTimer) {
        dispatch_source_cancel(self.checkTimer);
        self.checkTimer = nil;
    }
}

- (void)checkMainThread {
    NSDate *checkStartTime = [NSDate date];
    
    // 在主线程发送信号
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        weakSelf.lastResponseTime = [NSDate date];
        dispatch_semaphore_signal(weakSelf.semaphore);
    });
    
    // 等待主线程响应，超时时间为阈值
    dispatch_time_t timeout = dispatch_time(DISPATCH_TIME_NOW, (int64_t)(self.config.mainThreadBlockThreshold * NSEC_PER_SEC));
    
    long result = dispatch_semaphore_wait(self.semaphore, timeout);
    
    if (result != 0) {
        // 主线程未响应，检测到卡死
        NSTimeInterval blockDuration = [[NSDate date] timeIntervalSinceDate:checkStartTime];
        
        if (self.config.enableLogging && self.config.logLevel <= LagDetectionLevelWarning) {
            NSLog(@"⚠️ MainThreadMonitor: 检测到主线程阻塞 %.2fs", blockDuration);
        }
        
        // 使用 Mach API 收集主线程堆栈（此时主线程被阻塞，可以读取其真实堆栈）
        NSArray<NSString *> *stackSnapshot = nil;
        if (self.config.enableStackTrace) {
            stackSnapshot = [self.stackTraceCollector collectMainThreadStackUsingMach];
        }
        
        // 传递堆栈快照给 delegate（如果有的话）
        if ([self.delegate respondsToSelector:@selector(mainThreadMonitor:didDetectBlock:withStackSnapshot:)]) {
            [self.delegate mainThreadMonitor:self didDetectBlock:blockDuration withStackSnapshot:stackSnapshot];
        } else if ([self.delegate respondsToSelector:@selector(mainThreadMonitor:didDetectBlock:)]) {
            [self.delegate mainThreadMonitor:self didDetectBlock:blockDuration];
        }
    }
}

@end

