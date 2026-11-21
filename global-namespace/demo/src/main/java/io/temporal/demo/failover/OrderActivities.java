package io.temporal.demo.failover;

import io.temporal.activity.ActivityInterface;

@ActivityInterface
public interface OrderActivities {

  String step_1(String orderId);

  String step_2(String orderId);

  String step_3(String orderId);
}
