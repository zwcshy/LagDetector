//
//  LagInfo.h
//  LagDetection
//
//  卡死信息
//

#import <Foundation/Foundation.h>
@class LagSystemInfo;

NS_ASSUME_NONNULL_BEGIN

/// 卡死信息
@interface LagInfo : NSObject <NSCoding>

/// 卡死持续时间（秒）
@property (nonatomic, readonly) NSTimeInterval duration;

/// 卡死发生时间
@property (nonatomic, readonly) NSDate *timestamp;

/// 堆栈信息
@property (nonatomic, readonly) NSArray<NSString *> *stackTraces;

/// 当前FPS
@property (nonatomic, readonly) double currentFPS;

/// 系统信息
@property (nonatomic, readonly) LagSystemInfo *systemInfo;

- (instancetype)initWithDuration:(NSTimeInterval)duration
                       timestamp:(NSDate *)timestamp
                    stackTraces:(NSArray<NSString *> *)stackTraces
                      currentFPS:(double)currentFPS
                     systemInfo:(LagSystemInfo *)systemInfo;

/// 转换为字典（用于日志上报）
- (NSDictionary *)toDictionary;

@end

NS_ASSUME_NONNULL_END

