//
//  SystemInfo.h
//  LagDetection
//
//  系统信息
//

#import <Foundation/Foundation.h>
@class LagMemoryUsage;

NS_ASSUME_NONNULL_BEGIN

/// 系统信息
@interface LagSystemInfo : NSObject <NSCoding>

@property (nonatomic, readonly) NSString *deviceModel;
@property (nonatomic, readonly) NSString *systemVersion;
@property (nonatomic, readonly) LagMemoryUsage *memoryUsage;
@property (nonatomic, readonly) double cpuUsage;

- (instancetype)initWithDeviceModel:(NSString *)deviceModel
                       systemVersion:(NSString *)systemVersion
                        memoryUsage:(LagMemoryUsage *)memoryUsage
                           cpuUsage:(double)cpuUsage;

@end

NS_ASSUME_NONNULL_END

