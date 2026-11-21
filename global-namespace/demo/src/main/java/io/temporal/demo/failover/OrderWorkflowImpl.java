package io.temporal.demo.failover;

import io.temporal.activity.ActivityOptions;
import io.temporal.workflow.Workflow;

import java.time.Duration;
import java.util.List;

public class OrderWorkflowImpl implements OrderWorkflow {

    private final OrderActivities activities =
            Workflow.newActivityStub(
                    OrderActivities.class,
                    ActivityOptions.newBuilder().setStartToCloseTimeout(Duration.ofSeconds(10)).build());

    @Override
    public List<String> run(String orderId) {


        activities.step_1(orderId);
        Workflow.sleep(Duration.ofSeconds(10));

        activities.step_2(orderId);
        Workflow.sleep(Duration.ofSeconds(10));

        activities.step_3(orderId);
        Workflow.sleep(Duration.ofSeconds(10));

        return List.of();
    }
}
