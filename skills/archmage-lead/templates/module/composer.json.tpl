{
    "name": "%%{vendor}/module-%%{package}",
    "description": "%%{module}",
    "type": "magento2-module",
    "require": {
        "php": ">=8.1",
        "magento/framework": "*"
    },
    "autoload": {
        "files": ["registration.php"],
        "psr-4": {"%%{nsJson}\\": ""}
    }
}
