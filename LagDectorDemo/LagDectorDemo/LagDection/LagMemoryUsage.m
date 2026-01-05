//
//  LagMemoryUsage.m
//  LagDetection
//
//  内存使用情况
//

#import "LagMemoryUsage.h"

@implementation LagMemoryUsage

- (instancetype)initWithUsed:(int64_t)used total:(int64_t)total available:(int64_t)available {
    self = [super init];
    if (self) {
        _used = used;
        _total = total;
        _available = available;
    }
    return self;
}

#pragma mark - NSCoding

- (instancetype)initWithCoder:(NSCoder *)coder {
    self = [super init];
    if (self) {
        _used = [coder decodeInt64ForKey:@"used"];
        _total = [coder decodeInt64ForKey:@"total"];
        _available = [coder decodeInt64ForKey:@"available"];
    }
    return self;
}

- (void)encodeWithCoder:(NSCoder *)coder {
    [coder encodeInt64:self.used forKey:@"used"];
    [coder encodeInt64:self.total forKey:@"total"];
    [coder encodeInt64:self.available forKey:@"available"];
}

+ (BOOL)supportsSecureCoding {
    return YES;
}

@end

