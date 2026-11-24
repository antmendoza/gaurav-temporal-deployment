package io.temporal.demo.failover;

import io.temporal.activity.ActivityOptions;
import io.temporal.workflow.Workflow;

import java.time.Duration;
import java.util.List;
import java.util.StringTokenizer;

public class OrderWorkflowImpl implements OrderWorkflow {

    private final OrderActivities activities =
            Workflow.newActivityStub(
                    OrderActivities.class,
                    ActivityOptions.newBuilder().setStartToCloseTimeout(Duration.ofSeconds(10)).build());

    @Override
    public List<String> run(String orderId) {


        //different duration for each order
        int random1 = 10;
        try {
            StringTokenizer stringTokenizer = new StringTokenizer(orderId, "-");
            stringTokenizer.nextToken();
            stringTokenizer.nextToken();
            String st = stringTokenizer.nextToken();
            random1 = Integer.parseInt(st);
        } catch (Exception e) {
            random1 = Workflow.newRandom().nextInt(10) + 1;
        }
        int random = random1;


        for (int i = 0; i < random; i++) {

            activities.step_1(orderId);
            Workflow.sleep(Duration.ofSeconds(2));

            activities.step_2(orderId);
            Workflow.sleep(Duration.ofSeconds(2));

            activities.step_3(orderId);
            Workflow.sleep(Duration.ofSeconds(2));

        }


        return List.of();
    }


}
