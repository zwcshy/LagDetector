//
//  LagSystemInfoCollector.h
//  LagDetection
//
//  系统信息收集器
//

#import <Foundation/Foundation.h>
@class LagSystemInfo;

NS_ASSUME_NONNULL_BEGIN

/// 系统信息收集器
@interface LagSystemInfoCollector : NSObject

/// 收集系统信息
+ (LagSystemInfo *)collect;

@end

NS_ASSUME_NONNULL_END

