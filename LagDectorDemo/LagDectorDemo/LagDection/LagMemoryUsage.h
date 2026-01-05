//
//  LagMemoryUsage.h
//  LagDetection
//
//  内存使用情况
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// 内存使用情况
@interface LagMemoryUsage : NSObject <NSCoding>

/// 已使用内存（字节）
@property (nonatomic, readonly) int64_t used;

/// 总内存（字节）
@property (nonatomic, readonly) int64_t total;

/// 可用内存（字节）
@property (nonatomic, readonly) int64_t available;

- (instancetype)initWithUsed:(int64_t)used total:(int64_t)total available:(int64_t)available;

@end

NS_ASSUME_NONNULL_END

