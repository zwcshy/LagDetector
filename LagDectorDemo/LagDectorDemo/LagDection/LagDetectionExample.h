//
//  LagDetectionExample.h
//  LagDetection
//
//  Objective-C 使用示例
//

#import <Foundation/Foundation.h>
#import "LagDetection.h"

NS_ASSUME_NONNULL_BEGIN

/// 基础使用示例类
@interface LagDetectionExample : NSObject <LagDetectorDelegate>

/// 设置卡死检测
- (void)setupLagDetection;

/// 停止卡死检测
- (void)stopLagDetection;

/// 触发卡死（用于测试）
/// @param duration 卡死持续时间（秒），默认 0.6 秒
- (void)triggerLagWithDuration:(NSTimeInterval)duration;

/// 触发卡死（使用默认时长 0.6 秒）
- (void)triggerLag;

@end

NS_ASSUME_NONNULL_END

