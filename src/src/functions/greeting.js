const { app } = require('@azure/functions');

app.http('greeting', {
    methods: ['GET', 'POST'],
    authLevel: 'anonymous',
    handler: async (request, context) => {
        context.log(`Greeting function processed a request.`);

        const name = request.query.get('name') || (await request.text()) || 'World';

        return {
            body: `Hello, ${name}! Welcome to Azure Functions on a Consumption Plan (V1) with Node.js 22! 🎉`
        };
    }
});
