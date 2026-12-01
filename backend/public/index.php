<?php

declare(strict_types=1);

use App\Config\Config;
use App\Config\Database;
use App\Controllers\AuthController;
use App\Controllers\ConversationController;
use App\Controllers\HealthController;
use App\Controllers\MessageController;
use App\Controllers\UserController;
use App\Middleware\AuthMiddleware;
use App\Middleware\CorsMiddleware;
use App\Repositories\ConversationRepository;
use App\Repositories\MessageRepository;
use App\Repositories\TokenRepository;
use App\Repositories\UserRepository;
use App\Services\AuthService;
use App\Services\ConversationService;
use App\Services\MessageService;
use App\Support\HttpException;
use App\Support\Request;
use App\Support\Response;
use App\Support\Router;

$rootDir = dirname(__DIR__);
$vendorAutoload = $rootDir . '/vendor/autoload.php';

if (is_file($vendorAutoload)) {
    require_once $vendorAutoload;
} else {
    spl_autoload_register(static function (string $class) use ($rootDir): void {
        $map = [
            'App\\Config\\'       => $rootDir . '/src/config/',
            'App\\Controllers\\'  => $rootDir . '/src/controllers/',
            'App\\Middleware\\'   => $rootDir . '/src/middleware/',
            'App\\Services\\'     => $rootDir . '/src/services/',
            'App\\Repositories\\' => $rootDir . '/src/repositories/',
            'App\\Support\\'      => $rootDir . '/src/support/',
        ];

        foreach ($map as $prefix => $baseDir) {
            if (str_starts_with($class, $prefix)) {
                $relative = substr($class, strlen($prefix));
                $file = $baseDir . str_replace('\\', '/', $relative) . '.php';
                if (is_file($file)) {
                    require_once $file;
                }
                return;
            }
        }
    });
}

Config::loadEnv($rootDir . '/.env');
date_default_timezone_set(Config::get('APP_TIMEZONE', 'UTC') ?? 'UTC');

$request = new Request();
CorsMiddleware::handle($request);

try {
    $router = new Router();
    $healthController = new HealthController();

    $router->add('GET', '/', $healthController->index(...));
    $router->add('GET', '/api/health', $healthController->health(...));

    $pdo = Database::getConnection();
    $userRepo = new UserRepository($pdo);
    $tokenRepo = new TokenRepository($pdo);
    $convRepo = new ConversationRepository($pdo);
    $msgRepo = new MessageRepository($pdo);

    $authService = new AuthService($userRepo, $tokenRepo);
    $convService = new ConversationService($convRepo, $userRepo, $msgRepo);
    $msgService = new MessageService($msgRepo, $convRepo, $convService);

    $authMiddleware = new AuthMiddleware($authService);

    $authController = new AuthController($authService);
    $userController = new UserController($userRepo, $authService);
    $convController = new ConversationController($convService);
    $msgController = new MessageController($msgService);

    // Rotas de autenticacao
    $router->add('POST', '/api/auth/register', $authController->register(...));
    $router->add('POST', '/api/auth/login', $authController->login(...));
    $router->add('POST', '/api/auth/logout', $authController->logout(...), [$authMiddleware]);
    $router->add('GET', '/api/auth/me', $authController->me(...), [$authMiddleware]);

    // Rotas de usuarios / contatos
    $router->add('GET', '/api/users', $userController->index(...), [$authMiddleware]);
    $router->add('GET', '/api/users/search', $userController->search(...), [$authMiddleware]);
    $router->add('PUT', '/api/users/me', $userController->updateProfile(...), [$authMiddleware]);
    $router->add('PATCH', '/api/users/me', $userController->updateProfile(...), [$authMiddleware]);

    // Rotas de conversas
    $router->add('GET', '/api/conversations', $convController->index(...), [$authMiddleware]);
    $router->add('POST', '/api/conversations', $convController->store(...), [$authMiddleware]);

    // Rotas de mensagens e sincronizacao
    $router->add('GET', '/api/messages', $msgController->index(...), [$authMiddleware]);
    $router->add('POST', '/api/messages', $msgController->store(...), [$authMiddleware]);
    $router->add('POST', '/api/messages/read', $msgController->markRead(...), [$authMiddleware]);
    $router->add('GET', '/api/messages/sync', $msgController->sync(...), [$authMiddleware]);

    $router->dispatch($request);
} catch (HttpException $e) {
    Response::error($e->getMessage(), $e->statusCode, $e->details);
} catch (\Throwable $e) {
    $details = Config::isDebug() ? ['exception' => $e->getMessage()] : [];
    Response::error('Erro interno do servidor.', 500, $details);
}
