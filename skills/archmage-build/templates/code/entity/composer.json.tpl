{
    "name": "%%{vendorLower}/module-%%{moduleKebab}",
    "description": "%%{module}",
    "type": "magento2-module",
    "require": {
        "php": ">=8.1",
        "magento/framework": "*",
%%{packages}
    },
    "autoload": {
        "files": ["registration.php"],
        "psr-4": {"%%{nsJson}\\": ""}
    }
}
