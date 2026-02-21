<?php
if ((bool) getenv('PS_DEV_MODE')) {
    define('_PS_MODE_DEV_', (bool) getenv('PS_DEV_MODE'));
}
if ((bool) getenv('PS_HOST_MODE')) {
    define('_PS_HOST_MODE_', (bool) getenv('PS_HOST_MODE'));
}
