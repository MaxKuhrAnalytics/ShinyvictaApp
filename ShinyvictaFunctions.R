# Loading libraries
library(tidyverse)
library(lubridate)
library(shiny)
library(DT)

# Plotting function for Metrics
plot_metric = function(data, metric) {
  metric_col = switch(metric, # maps a short label to the actual value it stands for to simplify coding, "label" = "actual"
                      "views" = "view_count",
                      "likes" = "like_count",
                      "comments" = "comment_count",
                      "engagement" = "engagement")
  y_label = switch(metric, # maps a short label to the actual value it stands for to simplify coding, "label" = "actual"
                   "views" = "Total Views (Thousands)",
                   "likes" = "Total Likes (Thousands)",
                   "comments" = "Total Comments (Thousands)",
                   "engagement" = "Average Engagement Rate (%)")

  # Grabs data for given metric. Sum total for any metric except engagement, which is a ratio and is averaged
  plot_data = if (metric == "engagement") {
    data %>%
      group_by(year_month) %>% # groups by month and year
      summarise(total = mean(.data[[metric_col]], na.rm = TRUE)) %>% # averages data
      ungroup() # cheap insurance for bugs or glitches
  } else {
    data %>%
      group_by(year_month) %>% # groups by month and year
      summarise(total = sum(.data[[metric_col]], na.rm = TRUE)) %>% # sums data
      ungroup() # cheap insurance for bugs or glitches
  }

  # Plots total likes, views, comments, and average engagement by month
  # Overlays accompanying smooth line to visualize trajectory alongside scale
  p = ggplot(plot_data, aes(x = year_month, y = total)) +
    geom_line(color = "red", size = 1) + # plots a red line connecting data points
    geom_point(color = "blue", size = 2) + # plots blue data points
    geom_smooth(color = alpha("green", 0.7), size = 2, se = FALSE) + # overlays green smooth line
    labs(title = paste(y_label, "Over Time"),
         x = "Publication Month",
         y = y_label) +
    scale_x_date(date_breaks = "4 months", date_labels = "(%m-%y)") + # displays x-axis labels in 4-month intervals for readability
    theme_minimal()
  
  # Format non-engagement counts to thousands 
  if (metric != "engagement") {
    p = p + scale_y_continuous(labels = function(x) x / 1000)
  }
  
  return(p)
}

# Table function for a single metric
table_metric = function(data, metric, unique_tags) {
  metric_col = switch(metric, # maps a short label to the actual value it stands for to simplify coding, "label" = "actual"
                      "views" = "view_count",
                      "likes" = "like_count",
                      "comments" = "comment_count",
                      "engagement" = "engagement")
  metric_label = switch(metric, # maps a short label to the actual value it stands for to simplify coding, "label" = "actual"
                        "views" = "Views",
                        "likes" = "Likes",
                        "comments" = "Comments",
                        "engagement" = "Engagement (%)")
  
  # Top 5 videos
  top_videos = data %>%
    select(short_title, published_at, duration_type, !!sym(metric_col)) %>% # fetches title, pub date, duration type, and metric values
    arrange(desc(.data[[metric_col]])) %>% # orders data in descending order according to metric
    slice_head(n = 5) %>% # gives only the top 5
    rename(Title = short_title, `Publication Date` = published_at, # puts title, pub date, duration type, and metric in table
           `Duration Type` = duration_type, !!metric_label := !!sym(metric_col))
  
  # Top 5 tags by average metric value
  tag_metrics = map_dfr(unique_tags, function(tag) { # function that loops over every unique tag
    data %>%
      filter(str_detect(tags, fixed(tag, ignore_case = TRUE))) %>% # takes rows that only contain the current tag
      summarise(avg_metric = mean(.data[[metric_col]], na.rm = TRUE)) %>% # generates a column of the average metric
      mutate(Tag = tag) # adds unique column for the tag
  }) %>%
    arrange(desc(avg_metric)) %>% # arranges the averages in descending order
    slice_head(n = 5) %>% # gives only the top 5
    mutate(avg_metric = round(avg_metric, 2)) %>% # rounds to two decimal places
    rename(!!paste0("Avg ", metric_label) := avg_metric) # renames based on metric
  
  # Average metric
  avg_metric = data %>%
    summarise(avg = round(mean(.data[[metric_col]], na.rm = TRUE), 2)) %>% # averages the given metric, rounded to two decimals
    pull(avg)
  
  list(
    videos = top_videos,
    tags = tag_metrics,
    average = data.frame(Metric = paste("Average", metric_label), Value = avg_metric)
  )
}
