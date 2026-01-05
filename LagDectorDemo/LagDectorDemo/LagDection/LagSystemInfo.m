//
//  LagSystemInfo.m
//  LagDetection
//
//  系统信息
//

#import "LagSystemInfo.h"
#import "LagMemoryUsage.h"

@implementation LagSystemInfo

- (instancetype)initWithDeviceModel:(NSString *)deviceModel
                       systemVersion:(NSString *)systemVersion
                        memoryUsage:(LagMemoryUsage *)memoryUsage
                           cpuUsage:(double)cpuUsage {
    self = [super init];
    if (self) {
        _deviceModel = deviceModel ?: @"";
        _systemVersion = systemVersion ?: @"";
        _memoryUsage = memoryUsage;
        _cpuUsage = cpuUsage;
    }
    return self;
}

#pragma mark - NSCoding

- (instancetype)initWithCoder:(NSCoder *)coder {
    self = [super init];
    if (self) {
        _deviceModel = [coder decodeObjectOfClass:[NSString class] forKey:@"deviceModel"];
        _systemVersion = [coder decodeObjectOfClass:[NSString class] forKey:@"systemVersion"];
        _memoryUsage = [coder decodeObjectOfClass:[LagMemoryUsage class] forKey:@"memoryUsage"];
        _cpuUsage = [coder decodeDoubleForKey:@"cpuUsage"];
    }
    return self;
}

- (void)encodeWithCoder:(NSCoder *)coder {
    [coder encodeObject:self.deviceModel forKey:@"deviceModel"];
    [coder encodeObject:self.systemVersion forKey:@"systemVersion"];
    [coder encodeObject:self.memoryUsage forKey:@"memoryUsage"];
    [coder encodeDouble:self.cpuUsage forKey:@"cpuUsage"];
}

+ (BOOL)supportsSecureCoding {
    return YES;
}

@end

