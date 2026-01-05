//
//  LagDetectionConfig.m
//  LagDetection
//
//  卡死检测配置
//

#import "LagDetectionConfig.h"

@implementation LagDetectionConfig

- (instancetype)initWithMainThreadBlockThreshold:(NSTimeInterval)mainThreadBlockThreshold
                                lowFPSThreshold:(double)lowFPSThreshold
                       mainThreadCheckInterval:(NSTimeInterval)mainThreadCheckInterval
                            fpsSampleInterval:(NSTimeInterval)fpsSampleInterval
                              enableStackTrace:(BOOL)enableStackTrace
                              stackTraceDepth:(NSInteger)stackTraceDepth
                                enableLogging:(BOOL)enableLogging
                                     logLevel:(LagDetectionLevel)logLevel
                            saveReportsToFile:(BOOL)saveReportsToFile
                                reportSavePath:(nullable NSString *)reportSavePath
                  enableSystemInfoCollection:(BOOL)enableSystemInfoCollection {
    self = [super init];
    if (self) {
        _mainThreadBlockThreshold = mainThreadBlockThreshold;
        _lowFPSThreshold = lowFPSThreshold;
        _mainThreadCheckInterval = mainThreadCheckInterval;
        _fpsSampleInterval = fpsSampleInterval;
        _enableStackTrace = enableStackTrace;
        _stackTraceDepth = stackTraceDepth;
        _enableLogging = enableLogging;
        _logLevel = logLevel;
        _saveReportsToFile = saveReportsToFile;
        _reportSavePath = reportSavePath;
        _enableSystemInfoCollection = enableSystemInfoCollection;
    }
    return self;
}

+ (instancetype)defaultConfig {
    return [[self alloc] initWithMainThreadBlockThreshold:1  // 1000ms
                                          lowFPSThreshold:30.0  // 30 FPS
                                  mainThreadCheckInterval:1  // 1000ms检查一次
                                        fpsSampleInterval:2.0  // 2秒采样一次
                                         enableStackTrace:YES
                                          stackTraceDepth:20
                                            enableLogging:YES
                                                 logLevel:LagDetectionLevelInfo
                                        saveReportsToFile:YES
                                           reportSavePath:nil
                               enableSystemInfoCollection:YES];
}

+ (instancetype)performanceConfig {
    return [[self alloc] initWithMainThreadBlockThreshold:0.5
                                         lowFPSThreshold:50.0
                                    mainThreadCheckInterval:0.2  // 200ms检查一次
                                         fpsSampleInterval:2.0  // 2秒采样一次
                                           enableStackTrace:YES
                                           stackTraceDepth:10  // 减少堆栈深度
                                             enableLogging:YES
                                                  logLevel:LagDetectionLevelWarning  // 只记录警告和错误
                                         saveReportsToFile:NO  // 不保存文件
                                             reportSavePath:nil
                               enableSystemInfoCollection:NO];  // 不收集系统信息
}

+ (instancetype)accuracyConfig {
    return [[self alloc] initWithMainThreadBlockThreshold:0.3  // 300ms
                                         lowFPSThreshold:55.0  // 55 FPS
                                    mainThreadCheckInterval:0.05  // 50ms检查一次
                                         fpsSampleInterval:0.5  // 0.5秒采样一次
                                           enableStackTrace:YES
                                           stackTraceDepth:30  // 更深的堆栈
                                             enableLogging:YES
                                                  logLevel:LagDetectionLevelDebug  // 详细日志
                                         saveReportsToFile:YES
                                             reportSavePath:nil
                               enableSystemInfoCollection:YES];
}

@end

