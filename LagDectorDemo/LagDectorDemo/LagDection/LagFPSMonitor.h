//
//  FPSMonitor.h
//  LagDetection
//
//  FPS监控器 - 使用CADisplayLink实现高性能监控
//

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
@class LagDetectionConfig;

NS_ASSUME_NONNULL_BEGIN

@protocol LagFPSMonitorDelegate <NSObject>

- (void)fpsMonitor:(id)monitor didDetectLowFPS:(double)fps;

@end

/// FPS监控器
@interface LagFPSMonitor : NSObject

@property (nonatomic, readonly) double currentFPS;

- (instancetype)initWithConfig:(LagDetectionConfig *)config
                      delegate:(nullable id<LagFPSMonitorDelegate>)delegate;

- (void)start;
- (void)stop;

@end

NS_ASSUME_NONNULL_END

