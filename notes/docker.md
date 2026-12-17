D:\APPs\vak.life
|
v
Dockerfile
|
v
Docker Image
|
v
Docker Container
|
v
Next.js Application
|
v
http://localhost:3000

Dockerfile: Instructions for building the application image
.dockerignore: Excludes unnecessary files from the build context
compose.yaml: Defines how Docker runs the application

<!-- Commands -->

docker scout
docker build --no-cache -t vak-life:local .
docker scout quickview vak-life:local

<!-- Docker build -->

docker build -t vak-life:local .
