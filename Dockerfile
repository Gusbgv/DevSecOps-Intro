FROM python:3.12-alpine
ARG RELEASE=v1.2
ENV RELEASE=$RELEASE
WORKDIR /app
COPY app.py .
COPY releases/${RELEASE}/ ./
CMD ["python3", "app.py"]
