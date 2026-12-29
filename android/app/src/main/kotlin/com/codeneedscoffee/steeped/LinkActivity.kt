package com.codeneedscoffee.steeped

import android.app.Activity
import android.content.Intent
import android.os.Bundle

/**
 * Takes steeped:// links and hands them to [MainActivity], closing whatever is
 * on top of it, such as the browser tab a sign-in was done in.
 */
class LinkActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        startActivity(
            Intent(intent).setClass(this, MainActivity::class.java).setFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP,
            ),
        )
        finish()
    }
}
