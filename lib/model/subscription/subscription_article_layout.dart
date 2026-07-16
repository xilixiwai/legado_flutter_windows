enum SubscriptionArticleLayout { compact, featured, grid }

SubscriptionArticleLayout subscriptionArticleLayoutFor(int articleStyle) {
  switch (articleStyle) {
    case 1:
      return SubscriptionArticleLayout.featured;
    case 2:
      return SubscriptionArticleLayout.grid;
    default:
      return SubscriptionArticleLayout.compact;
  }
}
