//
//  ReleasesRelatedTableViewController.m
//  anixart-ios
//
//  Created by Toilettrauma on 13.06.2025.
//

#import <Foundation/Foundation.h>
#import "ReleaseRelatedTableViewController.h"
#import "LoadableView.h"
#import "StringCvt.h"
#import "AppColor.h"
#import "StarsVoteView.h"

@interface ReleaseRelatedTableViewCell ()
@property(nonatomic, retain) LoadableImageView* image_view;
@property(nonatomic, retain) UILabel* title_label;
@property(nonatomic, retain) UILabel* year_label;
@property(nonatomic, retain) UIImageView* star_image_view;
@property(nonatomic, retain) UILabel* rating_label;
@property(nonatomic, retain) UILabel* category_label;

@end

@interface ReleaseRelatedTableViewController ()

@end

@implementation ReleaseRelatedTableViewCell

+(NSString*)getIdentifier {
    return @"ReleaseRelatedTableViewCell";
}

-(instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuse_identifier {
    self = [super initWithStyle:style reuseIdentifier:reuse_identifier];
    
    [self setup];
    [self setupLayout];
    
    return self;
}

-(void)setup {
    _image_view = [LoadableImageView new];
    _image_view.clipsToBounds = YES;
    _image_view.layer.cornerRadius = 10;
    _image_view.contentMode = UIViewContentModeScaleAspectFill;
    self.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    self.backgroundColor = [AppColorProvider backgroundColor];
    UIView *rail = [UIView new];
    rail.backgroundColor = [AppColorProvider foregroundColor2];
    rail.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:rail];
    UIView *dot = [UIView new];
    dot.backgroundColor = [AppColorProvider primaryColor];
    dot.layer.cornerRadius = 4;
    dot.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:dot];
    [NSLayoutConstraint activateConstraints:@[
        [rail.widthAnchor constraintEqualToConstant:2],
        [rail.centerXAnchor constraintEqualToAnchor:self.layoutMarginsGuide.leadingAnchor constant:4],
        [rail.topAnchor constraintEqualToAnchor:self.topAnchor],
        [rail.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
        [dot.centerXAnchor constraintEqualToAnchor:rail.centerXAnchor],
        [dot.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [dot.widthAnchor constraintEqualToConstant:8],
        [dot.heightAnchor constraintEqualToConstant:8]
    ]];
    
    _title_label = [UILabel new];
    _title_label.numberOfLines = 2;
    _title_label.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
    
    _year_label = [UILabel new];
    
    _star_image_view = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"star.fill"]];
    
    _rating_label = [UILabel new];
    
    _category_label = [UILabel new];
    
    for (UILabel *label in @[_category_label,_year_label,_rating_label]) {
        label.font = [UIFont systemFontOfSize:13];
        label.adjustsFontSizeToFitWidth = YES;
        label.minimumScaleFactor = .8;
    }
    [self addSubview:_image_view];
    [self addSubview:_title_label];
    [self addSubview:_year_label];
    [self addSubview:_rating_label];
    [self addSubview:_star_image_view];
    [self addSubview:_category_label];
    
    _image_view.translatesAutoresizingMaskIntoConstraints = NO;
    _title_label.translatesAutoresizingMaskIntoConstraints = NO;
    _year_label.translatesAutoresizingMaskIntoConstraints = NO;
    _rating_label.translatesAutoresizingMaskIntoConstraints = NO;
    _star_image_view.translatesAutoresizingMaskIntoConstraints = NO;
    _category_label.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [_image_view.topAnchor constraintEqualToAnchor:self.layoutMarginsGuide.topAnchor],
        [_image_view.leadingAnchor constraintEqualToAnchor:self.layoutMarginsGuide.leadingAnchor constant:20],
        [_image_view.heightAnchor constraintEqualToAnchor:self.layoutMarginsGuide.heightAnchor],
        [_image_view.widthAnchor constraintEqualToAnchor:self.layoutMarginsGuide.heightAnchor multiplier:(10. / 16)],
        
        [_title_label.topAnchor constraintEqualToAnchor:self.layoutMarginsGuide.topAnchor],
        [_title_label.leadingAnchor constraintEqualToAnchor:_image_view.trailingAnchor constant:10],
        [_title_label.trailingAnchor constraintEqualToAnchor:self.layoutMarginsGuide.trailingAnchor constant:-22],
        
        [_year_label.topAnchor constraintEqualToAnchor:_title_label.bottomAnchor constant:8],
        [_year_label.leadingAnchor constraintEqualToAnchor:_title_label.leadingAnchor],
        
        [_rating_label.topAnchor constraintEqualToAnchor:_year_label.topAnchor],
        [_rating_label.leadingAnchor constraintGreaterThanOrEqualToAnchor:_year_label.trailingAnchor constant:8],
        [_rating_label.bottomAnchor constraintGreaterThanOrEqualToAnchor:_title_label.bottomAnchor],
        
        [_star_image_view.topAnchor constraintEqualToAnchor:_rating_label.topAnchor],
        [_star_image_view.leadingAnchor constraintGreaterThanOrEqualToAnchor:_rating_label.trailingAnchor constant:8],
        [_star_image_view.bottomAnchor constraintGreaterThanOrEqualToAnchor:_title_label.bottomAnchor],

        [_category_label.topAnchor constraintEqualToAnchor:_rating_label.topAnchor],
        [_category_label.leadingAnchor constraintEqualToAnchor:_star_image_view.trailingAnchor constant:8],
        [_category_label.trailingAnchor constraintEqualToAnchor:_title_label.trailingAnchor]
    ]];
}

-(void)setupLayout {
    _image_view.backgroundColor = [AppColorProvider foregroundColor1];
    _title_label.textColor = [AppColorProvider textColor];
    _year_label.textColor = [AppColorProvider textSecondaryColor];
    _rating_label.textColor = [AppColorProvider textSecondaryColor];
    _star_image_view.tintColor = [AppColorProvider textSecondaryColor];
    _category_label.textColor = [AppColorProvider textSecondaryColor];
}

-(void)setImageUrl:(NSURL*)url {
    [_image_view tryLoadImageWithURL:url];
}
-(void)setTitle:(NSString*)title {
    _title_label.text = title;
}
-(void)setYear:(NSString*)year {
    _year_label.text = year;
}
-(void)setRating:(NSString*)rating {
    _star_image_view.hidden = rating.doubleValue <= 0;
    _rating_label.text = _star_image_view.hidden ? @"" : rating;
}
-(void)setCategory:(NSString*)category {
    _category_label.text = category;
}
@end

@implementation ReleaseRelatedTableViewController

-(void)tableViewDidLoad {
    [self.tableView registerClass:ReleaseRelatedTableViewCell.class forCellReuseIdentifier:[ReleaseRelatedTableViewCell getIdentifier]];
}

-(CGFloat)tableView:(UITableView*)table_view heightForRowAtIndexPath:(NSIndexPath*)index_path {
    return 100;
}

-(UITableViewCell*)tableView:(UITableView*)table_view cellForRowAtIndexPath:(NSIndexPath*)index_path withRelease:(anixart::Release::Ptr)release {
    ReleaseRelatedTableViewCell* cell = [table_view dequeueReusableCellWithIdentifier:[ReleaseRelatedTableViewCell getIdentifier] forIndexPath:index_path];
    NSURL* image_url = [NSURL URLWithString:TO_NSSTRING(release->image_url)];
    double rating = round(release->grade * 10) / 10;
    NSString* category = [ReleasesPageableDataProvider getCategoryNameFor:release->category];
    
    [cell setImageUrl:image_url];
    [cell setTitle:TO_NSSTRING(release->title_ru)];
    [cell setYear:TO_NSSTRING(release->year)];
    [cell setRating:[@(rating) stringValue]];
    [cell setCategory:category];
    
    return cell;
}

@end
