# Strapi 5.28.0 Production Dockerfile
# Simple, tested approach

FROM node:20-alpine

# Set working directory
WORKDIR /opt/app

# Install dependencies for building
RUN apk add --no-cache \
    build-base \
    gcc \
    autoconf \
    automake \
    zlib-dev \
    libpng-dev \
    vips-dev \
    git

# Copy package files
COPY package.json package-lock.json ./

# Install dependencies
ENV NODE_ENV=production
RUN npm ci

# Copy application code
COPY . .

# Build Strapi admin
RUN npm run build

# Set environment
ENV NODE_ENV=production
ENV HOST=0.0.0.0
ENV PORT=1337

# Expose port
EXPOSE 1337

# Start Strapi
CMD ["npm", "run", "start"]
