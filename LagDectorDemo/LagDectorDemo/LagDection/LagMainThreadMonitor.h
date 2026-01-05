//
//  LagMainThreadMonitor.h
//  LagDetection
//
//  主线程监控器 - 低侵入性实现
//

#import <Foundation/Foundation.h>
@class LagDetectionConfig;
@class LagStackTraceCollector;

NS_ASSUME_NONNULL_BEGIN

@class LagMainThreadMonitor;

@protocol LagMainThreadMonitorDelegate <NSObject>

@required
- (void)mainThreadMonitor:(LagMainThreadMonitor *)monitor didDetectBlock:(NSTimeInterval)duration;

@optional
/// 检测到阻塞时，同时传递主线程堆栈快照（在阻塞前收集的）
- (void)mainThreadMonitor:(LagMainThreadMonitor *)monitor didDetectBlock:(NSTimeInterval)duration withStackSnapshot:(NSArray<NSString *> *)stackSnapshot;

@end

/// 主线程监控器
@interface LagMainThreadMonitor : NSObject

- (instancetype)initWithConfig:(LagDetectionConfig *)config
                      delegate:(nullable id<LagMainThreadMonitorDelegate>)delegate;

- (void)start;
- (void)stop;
- (void)checkMainThread;

@end

NS_ASSUME_NONNULL_END

