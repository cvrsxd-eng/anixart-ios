//
//  ReleaseTableViewCell.m
//  anixart-ios
//
//  Created by Toilettrauma on 16.04.2025.
//

#import <Foundation/Foundation.h>
#import "ReleaseTableViewCell.h"
#import "LoadableView.h"
#import "AppColor.h"
#import "StringCvt.h"
#import "ProfileListsView.h"

@interface ReleaseTableViewCell ()
@property(nonatomic, retain) LoadableImageView* image_view;
@property(nonatomic, retain) UILabel* title_label;
@property(nonatomic, retain) UILabel* description_label;
@property(nonatomic, retain) UILabel* ep_count_label;
@property(nonatomic, strong) UILabel *badge;
@property(nonatomic, strong) UILabel *dateLabel;
@property(nonatomic, strong) UIButton *more;

@end

@implementation ReleaseTableViewCell

static const CGFloat RATING_BADGE_HEIGHT = 35;

+(NSString*)getIdentifier {
    return @"ReleaseTableViewCell";
}

+(UIColor*)getBadgeColor:(double)rating {
    if (rating >= 4) {
        return [UIColor systemGreenColor];
    }
    else if (rating >= 3) {
        return[UIColor systemOrangeColor];
    }
    else if (rating > 0) {
        return [UIColor systemRedColor];
    }
    else {
        return [UIColor systemGrayColor];
    }
}

-(instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuse_identifier {
    self = [super initWithStyle:style reuseIdentifier:reuse_identifier];
    
    if (!self) return nil;
    self.backgroundColor = [AppColorProvider backgroundColor];
    _image_view = [LoadableImageView new];
    _image_view.backgroundColor = [AppColorProvider foregroundColor1];
    _image_view.layer.cornerRadius = 16;
    _image_view.clipsToBounds = YES;
    _image_view.contentMode = UIViewContentModeScaleAspectFill;
    _title_label = [UILabel new];
    _title_label.numberOfLines = 2;
    _title_label.font = [UIFont systemFontOfSize:16.5 weight:UIFontWeightSemibold];
    _title_label.textColor = [AppColorProvider textColor];
    _ep_count_label = [UILabel new];
    _ep_count_label.font = [UIFont systemFontOfSize:14.5];
    _ep_count_label.textColor = [AppColorProvider textSecondaryColor];
    _description_label = [UILabel new];
    _description_label.numberOfLines = 4;
    _description_label.font = [UIFont systemFontOfSize:13.5];
    _description_label.textColor = [AppColorProvider textSecondaryColor];
    _badge = [UILabel new];
    _badge.textColor = UIColor.whiteColor;
    _badge.font = [UIFont systemFontOfSize:12 weight:UIFontWeightSemibold];
    _badge.textAlignment = NSTextAlignmentCenter;
    _badge.adjustsFontSizeToFitWidth = YES;
    _badge.layer.cornerRadius = 10;
    _badge.clipsToBounds = YES;
    _dateLabel = [UILabel new];
    _dateLabel.font = [UIFont systemFontOfSize:14];
    _dateLabel.textAlignment = NSTextAlignmentCenter;
    _dateLabel.textColor = [AppColorProvider textSecondaryColor];
    _dateLabel.backgroundColor = [AppColorProvider foregroundColor1];
    _dateLabel.layer.cornerRadius = 6;
    _dateLabel.clipsToBounds = YES;
    _more = [UIButton buttonWithType:UIButtonTypeSystem];
    [_more setImage:[UIImage systemImageNamed:@"ellipsis"] forState:UIControlStateNormal];
    _more.imageView.transform = CGAffineTransformMakeRotation(M_PI_2);
    _more.tintColor = UIColor.secondaryLabelColor;
    _more.showsMenuAsPrimaryAction = YES;
    _more.accessibilityLabel = @"Действия";
    for (UIView *v in @[_image_view,_title_label,_ep_count_label,_dateLabel,_description_label,_badge,_more])
        [self.contentView addSubview:v];
    return self;
}
-(void)layoutSubviews {
    [super layoutSubviews];
    CGFloat width = self.contentView.bounds.size.width;
    CGFloat poster = MIN(104, floor(width * .27)), x = 16 + poster + (width < 360 ? 16 : 24);
    CGFloat space = MAX(1, width - x - 16);
    _image_view.frame = CGRectMake(16, 15, poster, poster * 1.5);
    _badge.frame = CGRectMake(22, CGRectGetMaxY(_image_view.frame) - 14, MAX(1,poster-12), 20);
    _more.frame = CGRectMake(width - 44, 3, 44, 44);
    CGFloat titleWidth = MAX(1,space-24);
    CGFloat h = ceil([_title_label sizeThatFits:CGSizeMake(titleWidth, 45)].height);
    _title_label.frame = CGRectMake(x, 14, titleWidth, MIN(44,h));
    CGFloat y = CGRectGetMaxY(_title_label.frame)+5;
    _ep_count_label.frame = CGRectMake(x,y,space,19);
    y += 25;
    if (!_dateLabel.hidden) {
        _dateLabel.frame = CGRectMake(x,y,MIN(space,_dateLabel.intrinsicContentSize.width+16),26);
        y += 32;
    }
    CGFloat maxHeight = MAX(0, self.contentView.bounds.size.height - 12 - y);
    CGFloat bodyHeight = [_description_label sizeThatFits:CGSizeMake(space,maxHeight)].height;
    _description_label.frame = CGRectMake(x,y,space,MIN(maxHeight,ceil(bodyHeight)));
}
-(void)configure:(anixart::Release::Ptr)release menu:(UIMenu*)menu {
    [_image_view tryLoadImageWithURL:[NSURL URLWithString:TO_NSSTRING(release->image_url)]];
    _title_label.text = TO_NSSTRING(release->title_ru);
    _more.menu = menu;
    _more.hidden = !menu;
    int total = release->episodes_total, aired = MAX(0,release->episodes_released);
    NSString *count = total > 0 ? [@(total) stringValue] : @"?";
    BOOL upcoming = release->status == anixart::Release::Status::Upcoming;
    NSString *episodes;
    if (upcoming) episodes = [NSString stringWithFormat:@"Анонс  %@ эп",count];
    else if (release->status == anixart::Release::Status::Ongoing || (aired && total > aired))
        episodes = [NSString stringWithFormat:@"%d из %@ эп",aired,count];
    else episodes = [NSString stringWithFormat:@"%@ эп",total > 0 || !aired ? count : [@(aired) stringValue]];
    _ep_count_label.text = release->grade > 0 ? [episodes stringByAppendingFormat:@"  •  %.1f ★",release->grade] : episodes;
    _dateLabel.text = !release->release_date.empty() ? TO_NSSTRING(release->release_date) : TO_NSSTRING(release->year);
    _dateLabel.hidden = !upcoming || !_dateLabel.text.length;
    NSString *body = !release->description.empty() ? TO_NSSTRING(release->description) : (upcoming ? @"" : @"Описание не указано");
    NSMutableParagraphStyle *paragraph = [NSMutableParagraphStyle new];
    paragraph.lineSpacing = 3;
    paragraph.lineBreakMode = NSLineBreakByTruncatingTail;
    _description_label.attributedText = [[NSAttributedString alloc] initWithString:body ?: @"" attributes:@{NSParagraphStyleAttributeName:paragraph,NSFontAttributeName:_description_label.font,NSForegroundColorAttributeName:[AppColorProvider textSecondaryColor]}];
    auto status = release->profile_list_status;
    _badge.hidden = status == anixart::Profile::ListStatus::NotWatching;
    if (!_badge.hidden) {
        _badge.text = [ProfileListsView getListStatusName:status].lowercaseString;
        _badge.textColor = status == anixart::Profile::ListStatus::HoldOn ? UIColor.blackColor : UIColor.whiteColor;
        _badge.backgroundColor = [[ProfileListsView getColorForListStatus:status] colorWithAlphaComponent:.92];
    }
    [self setNeedsLayout];
}
-(void)showEpisode:(NSString*)episode time:(NSString*)time {
    _dateLabel.hidden = YES;
    NSMutableAttributedString *detail = [NSMutableAttributedString new];
    NSArray *lines = @[episode.length ? episode : @"Серия не указана",time.length ? time : @"Время неизвестно"];
    for (NSInteger i=0;i<2;++i) {
        NSTextAttachment *icon = [NSTextAttachment new];
        UIImage *symbol = [UIImage systemImageNamed:i ? @"clock" : @"checkmark.circle"];
        icon.image = [symbol imageWithTintColor:i ? UIColor.systemTealColor : UIColor.systemPinkColor renderingMode:UIImageRenderingModeAlwaysOriginal];
        icon.bounds = CGRectMake(0,-3,15,15);
        [detail appendAttributedString:[NSAttributedString attributedStringWithAttachment:icon]];
        [detail appendAttributedString:[[NSAttributedString alloc] initWithString:[NSString stringWithFormat:@"  %@%@",lines[i],i ? @"" : @"\n"]]];
    }
    NSMutableParagraphStyle *style = [NSMutableParagraphStyle new];
    style.paragraphSpacing = 9;
    style.lineBreakMode = NSLineBreakByTruncatingTail;
    [detail addAttributes:@{NSParagraphStyleAttributeName:style,NSFontAttributeName:[UIFont systemFontOfSize:14],NSForegroundColorAttributeName:[AppColorProvider textSecondaryColor]} range:NSMakeRange(0,detail.length)];
    _description_label.attributedText = detail;
    [self setNeedsLayout];
}
@end
