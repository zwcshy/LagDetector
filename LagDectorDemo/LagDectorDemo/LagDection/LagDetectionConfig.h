//
//  LagDetectionConfig.h
//  LagDetection
//
//  卡死检测配置
//

#import <Foundation/Foundation.h>
#import "LagDetectionLevel.h"

NS_ASSUME_NONNULL_BEGIN

/// 卡死检测配置
@interface LagDetectionConfig : NSObject

/// 主线程阻塞阈值（秒），超过此时间认为卡死
@property (nonatomic) NSTimeInterval mainThreadBlockThreshold;

/// FPS阈值，低于此值认为帧率过低
@property (nonatomic) double lowFPSThreshold;

/// 主线程检查间隔（秒）
@property (nonatomic) NSTimeInterval mainThreadCheckInterval;

/// FPS采样间隔（秒）
@property (nonatomic) NSTimeInterval fpsSampleInterval;

/// 是否收集堆栈信息
@property (nonatomic) BOOL enableStackTrace;

/// 堆栈深度
@property (nonatomic) NSInteger stackTraceDepth;

/// 是否启用日志
@property (nonatomic) BOOL enableLogging;

/// 日志级别
@property (nonatomic) LagDetectionLevel logLevel;

/// 是否保存报告到文件
@property (nonatomic) BOOL saveReportsToFile;

/// 报告保存路径（可选）
@property (nonatomic, nullable) NSString *reportSavePath;

/// 是否启用系统信息收集
@property (nonatomic) BOOL enableSystemInfoCollection;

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
                  enableSystemInfoCollection:(BOOL)enableSystemInfoCollection;

/// 默认配置
+ (instancetype)defaultConfig;

/// 高性能配置（降低采样频率，减少开销）
+ (instancetype)performanceConfig;

/// 高精度配置（提高采样频率，更详细的追踪）
+ (instancetype)accuracyConfig;

@end

NS_ASSUME_NONNULL_END

