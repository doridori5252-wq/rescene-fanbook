package com.ondam.review;

import android.app.Activity;
import com.google.android.play.core.review.ReviewManager;
import com.google.android.play.core.review.ReviewManagerFactory;
import org.apache.cordova.CallbackContext;
import org.apache.cordova.CordovaPlugin;
import org.json.JSONArray;

/** 구글 플레이 앱 안 별점 창 (Play In-App Review) */
public class PlayReview extends CordovaPlugin {
    @Override
    public boolean execute(String action, JSONArray args, CallbackContext cb) {
        if (!"ask".equals(action)) return false;
        final Activity a = cordova.getActivity();
        a.runOnUiThread(() -> {
            ReviewManager m = ReviewManagerFactory.create(a);
            m.requestReviewFlow().addOnCompleteListener(req -> {
                if (req.isSuccessful() && !a.isFinishing()) {
                    m.launchReviewFlow(a, req.getResult()).addOnCompleteListener(r -> cb.success());
                } else {
                    cb.error("unavailable");
                }
            });
        });
        return true;
    }
}
