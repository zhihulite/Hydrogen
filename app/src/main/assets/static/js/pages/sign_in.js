// pages/sign_in.js - 登录页面
(() => {
    const SignInPage = {
        name: 'SignInPage',

        init() {
            HydrogenCore.api.sendMessage('debug_signin_init', window.location.href);
            this.initFetchInterceptor();
        },

        initFetchInterceptor() {
            FetchManager.registerOnce('sign_in', {
                matcher: (url) => typeof url === 'string' && url.includes('/oauth/sign_in'),
                after: async (res) => {
                    HydrogenCore.api.sendMessage('debug_signin_after', 'status=' + res.status);
                    if (res.status === 200) {
                        const data = await res.text();
                        if (data && data.includes('access_token')) {
                            HydrogenCore.api.sendMessage('login_success', data);
                            return true
                        }
                    }
                }
            });
        }
    };

    window.SignInPage = SignInPage;
})();