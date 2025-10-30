# uses a stable image from devops team
FROM harbor.dell.com/devops-images/deb-python-devops/3.11:latest

COPY --from=harbor.dell.com/observability-monitoring/dynatrace/oneagent-codemodules:latest / /
ENV LD_PRELOAD /opt/dynatrace/oneagent/agent/lib64/liboneagentproc.so
ENV MEMORY_SCHEMA agent_memory_dev

# upgrade system packages
RUN apt-get -y --fix-missing update && \
  apt-get -y upgrade && \ 
  apt-get install libpq-dev -y && \
  apt-get clean && \ 
  rm -rf /var/lib/{apt,dpkg,cache,log}/

# add user and runs the app as non-root user
RUN adduser --disabled-password -u 1001 appuser --gecos ""

# set the workdir
WORKDIR /app

# copy requirements
COPY ./requirements.txt /app/requirements.txt

# install the requirements
RUN pip install --no-cache-dir --upgrade pip && \
  pip install --no-cache-dir -r /app/requirements.txt

# copy source code
COPY . /app/

# appuser owns /app and python packages
RUN chown -R appuser .
RUN chown -R appuser /.local

# run as non-root user
USER appuser

# add the local bin to PATH
ENV PATH="/home/appuser/.local/bin:${PATH}"
ENV PYTHONPATH=/app

# run the app
CMD ["uvicorn", "main:app", "--host", "0.0.0.0", "--port", "8080"]
