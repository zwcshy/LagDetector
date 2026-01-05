//
//  LagFPSMonitor.m
//  LagDetection
//
//  FPS监控器 - 使用CADisplayLink实现高性能监控
//

#import "LagFPSMonitor.h"
#import "LagDetectionConfig.h"
#import "LagDetectionLevel.h"

@interface LagFPSMonitor ()

@property (nonatomic, strong) LagDetectionConfig *config;
@property (nonatomic, weak) id<LagFPSMonitorDelegate> delegate;
@property (nonatomic, strong) CADisplayLink *displayLink;
@property (nonatomic, assign) CFTimeInterval lastTimestamp;
@property (nonatomic, assign) NSInteger frameCount;
@property (nonatomic, strong) NSMutableArray<NSNumber *> *fpsHistory;
@property (nonatomic, strong) NSTimer *sampleTimer;
@property (nonatomic, assign) BOOL isMonitoring;
@property (nonatomic, assign) double currentFPS;

@end

@implementation LagFPSMonitor

- (instancetype)initWithConfig:(LagDetectionConfig *)config
                      delegate:(id<LagFPSMonitorDelegate>)delegate {
    self = [super init];
    if (self) {
        _config = config;
        _delegate = delegate;
        _fpsHistory = [NSMutableArray array];
        _currentFPS = 60.0;
    }
    return self;
}

- (void)start {
    if (self.isMonitoring) {
        return;
    }
    
    self.isMonitoring = YES;
    self.lastTimestamp = 0;
    self.frameCount = 0;
    [self.fpsHistory removeAllObjects];
    
    // 使用CADisplayLink监控帧率
    self.displayLink = [CADisplayLink displayLinkWithTarget:self selector:@selector(displayLinkTick:)];
    [self.displayLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
    
    // 定时采样FPS
    __weak typeof(self) weakSelf = self;
    self.sampleTimer = [NSTimer scheduledTimerWithTimeInterval:self.config.fpsSampleInterval
                                                       repeats:YES
                                                         block:^(NSTimer * _Nonnull timer) {
        [weakSelf sampleFPS];
    }];
}

- (void)stop {
    if (!self.isMonitoring) {
        return;
    }
    
    self.isMonitoring = NO;
    [self.displayLink invalidate];
    self.displayLink = nil;
    [self.sampleTimer invalidate];
    self.sampleTimer = nil;
}

- (void)displayLinkTick:(CADisplayLink *)displayLink {
    if (self.lastTimestamp == 0) {
        self.lastTimestamp = displayLink.timestamp;
        return;
    }
    
    self.frameCount++;
    
    // 计算FPS
    CFTimeInterval elapsed = displayLink.timestamp - self.lastTimestamp;
    if (elapsed >= 1.0) {
        double fps = (double)self.frameCount / elapsed;
        self.currentFPS = fps;
        self.frameCount = 0;
        self.lastTimestamp = displayLink.timestamp;
        
        // 记录FPS历史
        [self.fpsHistory addObject:@(fps)];
        if (self.fpsHistory.count > 10) {
            [self.fpsHistory removeObjectAtIndex:0];
        }
    }
}

- (void)sampleFPS {
    // 计算平均FPS
    double averageFPS = self.currentFPS;
    if (self.fpsHistory.count > 0) {
        double sum = 0;
        for (NSNumber *fps in self.fpsHistory) {
            sum += fps.doubleValue;
        }
        averageFPS = sum / self.fpsHistory.count;
    }
    
    if (averageFPS < self.config.lowFPSThreshold) {
        if (self.config.enableLogging && self.config.logLevel <= LagDetectionLevelWarning) {
            NSLog(@"⚠️ LagFPSMonitor: 检测到低帧率 %.1f FPS", averageFPS);
        }
        
        if ([self.delegate respondsToSelector:@selector(fpsMonitor:didDetectLowFPS:)]) {
            [self.delegate fpsMonitor:self didDetectLowFPS:averageFPS];
        }
    }
}

@end

